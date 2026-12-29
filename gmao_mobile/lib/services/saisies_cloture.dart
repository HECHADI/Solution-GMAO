import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/intervention.dart';
import '../models/saisie_cloture.dart';
import 'stockage_local.dart';

/// Saisies de clôture du technicien connecté, conservées sur le téléphone :
/// brouillons, clôtures en attente d'envoi et clôtures refusées.
///
/// Chaque technicien ne voit que les siennes ; celles d'un technicien
/// déconnecté l'attendent sur le téléphone.
class SaisiesCloture extends ChangeNotifier {
  SaisiesCloture(this._stockage);

  /// Attente avant d'écrire un brouillon, pour ne pas écrire à chaque lettre.
  static const Duration _delaiBrouillon = Duration(milliseconds: 500);

  final StockageLocal _stockage;

  int? _technicienId;
  final Map<int, SaisieCloture> _saisies = {};
  Future<void> _chargement = Future.value();

  /// Écritures une par une, dans l'ordre.
  Future<void> _ecritures = Future.value();
  final Map<SaisieCloture, Timer> _aEcrire = {};

  int? get technicienId => _technicienId;

  List<SaisieCloture> get enAttente => _dansLEtat(EtatSaisie.enAttente);
  List<SaisieCloture> get refusees => _dansLEtat(EtatSaisie.refusee);

  /// Dans l'ordre où le technicien les a validées.
  List<SaisieCloture> _dansLEtat(EtatSaisie etat) =>
      _saisies.values.where((s) => s.etat == etat).toList()
        ..sort((a, b) => (a.clotureeLe ?? DateTime(0)).compareTo(b.clotureeLe ?? DateTime(0)));

  /// État de la clôture d'une intervention (brouillon si rien n'est validé).
  EtatSaisie etatDe(int interventionId) =>
      _saisies[interventionId]?.etat ?? EtatSaisie.brouillon;

  // ---------------------------------------------------------------------------
  // Session
  // ---------------------------------------------------------------------------

  /// À la connexion : relit les saisies de ce technicien.
  Future<void> charger(int technicienId) => _chargement = _charger(technicienId);

  Future<void> _charger(int technicienId) async {
    _technicienId = technicienId;
    _saisies.clear();
    await toutEcrire();
    try {
      final photosUtiles = <String>{};
      var toutLu = true;
      final lues = <SaisieCloture>[];
      for (final cle in await _stockage.cles(SaisieCloture.prefixeCles(technicienId))) {
        try {
          final saisie = SaisieCloture.fromJson(
            technicienId,
            jsonDecode(await _stockage.lire(cle) as String) as Map<String, dynamic>,
          );
          photosUtiles.addAll(saisie.photosEcrites);
          lues.add(saisie);
        } catch (_) {
          toutLu = false; // illisible : laissée telle quelle, ses photos aussi
        }
      }
      if (_technicienId != technicienId) return; // déconnecté entre-temps
      for (final saisie in lues) {
        _saisies.putIfAbsent(saisie.interventionId, () => saisie);
      }
      if (toutLu) {
        final photos = await _stockage.cles(SaisieCloture.prefixePhotos(technicienId));
        await _stockage.supprimer(photos.where((cle) => !photosUtiles.contains(cle)));
      }
    } catch (_) {
      // Stockage indisponible : l'application fonctionne sans saisies relues.
    }
    notifyListeners();
  }

  /// À la déconnexion : les saisies restent sur le téléphone.
  void decharger() {
    toutEcrire();
    _technicienId = null;
    _saisies.clear();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Saisies
  // ---------------------------------------------------------------------------

  /// Saisie existante avec ses photos, ou nouvelle saisie vide.
  Future<SaisieCloture> ouvrir(Intervention intervention) async {
    await _chargement;
    final saisie = _saisies.putIfAbsent(
      intervention.id,
      () => SaisieCloture(
        technicienId: _technicienId ?? 0,
        interventionId: intervention.id,
        titre: intervention.titre,
      ),
    );
    try {
      await chargerPhotos(saisie);
    } catch (_) {
      // Lecture impossible : la saisie s'ouvre, les photos restent enregistrées.
    }
    return saisie;
  }

  /// Relit les photos du téléphone. Une photo introuvable est retirée ; si la
  /// lecture échoue, l'erreur est transmise (ne pas envoyer sans les photos).
  Future<void> chargerPhotos(SaisieCloture saisie) async {
    for (final photo in List.of(saisie.photos)) {
      if (photo.octets != null) continue;
      final octets = await _stockage.lire(photo.cle);
      if (octets is Uint8List) {
        photo.octets = octets;
      } else {
        saisie.photos.remove(photo);
      }
    }
  }

  /// Brouillon modifié : écrit un peu plus tard.
  void modifiee(SaisieCloture saisie) {
    if (saisie.supprimee) return;
    _aEcrire[saisie]?.cancel();
    _aEcrire[saisie] = Timer(_delaiBrouillon, () => _enregistrerSansErreur(saisie));
  }

  /// Écrit tout de suite les brouillons modifiés (application mise en veille…).
  Future<void> toutEcrire() async {
    for (final saisie in List.of(_aEcrire.keys)) {
      await _enregistrerSansErreur(saisie);
    }
  }

  Future<void> _enregistrerSansErreur(SaisieCloture saisie) async {
    try {
      await enregistrer(saisie);
    } catch (_) {
      // La saisie reste en mémoire ; voir SaisieCloture.surTelephone.
    }
  }

  /// Écrit [saisie] maintenant. Lève une erreur si le téléphone refuse.
  Future<void> enregistrer(SaisieCloture saisie) {
    _aEcrire.remove(saisie)?.cancel();
    return _aLaSuite(() async {
      if (saisie.supprimee) return;
      try {
        if (saisie.etat == EtatSaisie.brouillon && saisie.estVide) {
          await _stockage.supprimer([saisie.cle, ...saisie.photosEcrites]);
          saisie.photosEcrites.clear();
        } else {
          // Photos d'abord : une saisie ne désigne jamais une photo absente.
          final nouvelles = {
            for (final p in saisie.photos)
              if (p.octets != null && !saisie.photosEcrites.contains(p.cle)) p.cle: p.octets!,
          };
          final utiles = {for (final p in saisie.photos) p.cle};
          await _stockage.ecrire({...nouvelles, saisie.cle: jsonEncode(saisie.toJson())});
          saisie.photosEcrites.addAll(nouvelles.keys);
          final retirees = saisie.photosEcrites.difference(utiles);
          if (retirees.isNotEmpty) await _stockage.supprimer(retirees);
          saisie.photosEcrites.removeAll(retirees);
        }
        saisie.surTelephone = true;
      } catch (_) {
        saisie.surTelephone = false;
        rethrow;
      }
    });
  }

  /// Change l'état d'une saisie. Même si l'écriture échoue, l'état en mémoire
  /// est à jour ([SaisieCloture.surTelephone] indique le problème).
  Future<void> passer(SaisieCloture saisie, EtatSaisie etat, {String? message}) async {
    saisie
      ..etat = etat
      ..message = message;
    await _enregistrerSansErreur(saisie);
    notifyListeners();
  }

  /// La clôture est arrivée sur le serveur, ou le technicien l'abandonne.
  Future<void> supprimer(SaisieCloture saisie) async {
    saisie.supprimee = true;
    _aEcrire.remove(saisie)?.cancel();
    if (_saisies[saisie.interventionId] == saisie) _saisies.remove(saisie.interventionId);
    notifyListeners();
    try {
      await _aLaSuite(
        () => _stockage.supprimer([saisie.cle, ...saisie.photosEcrites]),
      );
    } catch (_) {
      // Au pire elle sera renvoyée : le serveur refuse une seconde clôture.
    }
  }

  Future<void> _aLaSuite(Future<void> Function() operation) {
    final resultat = _ecritures.then((_) => operation());
    _ecritures = resultat.catchError((_) {});
    return resultat;
  }
}
