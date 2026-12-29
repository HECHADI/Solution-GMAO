import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/intervention_detail.dart';
import '../models/saisie_cloture.dart';
import 'api_exception.dart';
import 'intervention_service.dart';
import 'saisies_cloture.dart';

enum ResultatEnvoi {
  /// Enregistrée par le serveur.
  envoyee,

  /// Pas de réponse : reste sur le téléphone, nouvel essai automatique.
  enAttente,

  /// Refusée par le serveur : à corriger par le technicien.
  refusee,
}

/// Envoie les clôtures validées, tout de suite ou dès que le serveur répond.
///
/// Les essais ont lieu toutes les 30 secondes tant qu'il reste une clôture en
/// attente et que l'application est ouverte, au retour dans l'application, et
/// quand la liste vient de se charger. Pas d'envoi quand l'application est
/// fermée.
class EnvoiClotures extends ChangeNotifier {
  EnvoiClotures(this._interventions, this._saisies);

  static const Duration intervalle = Duration(seconds: 30);

  final InterventionService _interventions;
  final SaisiesCloture _saisies;

  bool _actif = false;
  Timer? _prochainEssai;
  Future<void>? _passage;
  final Map<int, Future<ResultatEnvoi>> _envois = {};
  final _envoyees = StreamController<SaisieCloture>.broadcast();

  /// Clôtures reçues par le serveur.
  Stream<SaisieCloture> get envoyees => _envoyees.stream;

  bool get enCours => _envois.isNotEmpty;
  bool envoiEnCours(int interventionId) => _envois.containsKey(interventionId);

  /// Technicien connecté et application à l'écran.
  void activer() {
    _actif = true;
    envoyerTout();
  }

  /// Déconnexion, ou application en arrière-plan.
  void suspendre() {
    _actif = false;
    _prochainEssai?.cancel();
    _prochainEssai = null;
  }

  @override
  void dispose() {
    suspendre();
    _envoyees.close();
    super.dispose();
  }

  /// Le technicien a validé : la clôture est d'abord écrite sur le téléphone,
  /// puis envoyée. Fermer l'application pendant l'envoi ne perd donc rien.
  Future<ResultatEnvoi> validerEtEnvoyer(SaisieCloture saisie, Uint8List signaturePng) async {
    saisie
      ..signaturePng = signaturePng
      ..clotureeLe = DateTime.now().toUtc();
    await _saisies.passer(saisie, EtatSaisie.enAttente);
    final resultat = await envoyer(saisie);
    _planifier();
    return resultat;
  }

  /// Essaie d'envoyer tout ce qui attend, dans l'ordre. Un seul passage à la fois.
  Future<void> envoyerTout() => _passage ??= _envoyerTout().whenComplete(() {
        _passage = null;
        _planifier();
      });

  Future<void> _envoyerTout() async {
    for (final saisie in _saisies.enAttente) {
      // Un autre technicien a pu se connecter pendant l'envoi précédent.
      if (!_actif || saisie.technicienId != _saisies.technicienId) return;
      final resultat = await envoyer(saisie);
      if (resultat == ResultatEnvoi.enAttente && _serveurInjoignable) return;
    }
  }

  void _planifier() {
    _prochainEssai?.cancel();
    _prochainEssai = _actif && _saisies.enAttente.isNotEmpty
        ? Timer(intervalle, envoyerTout)
        : null;
  }

  bool _serveurInjoignable = false;

  /// Un envoi. Deux demandes simultanées pour la même intervention partagent
  /// le même envoi.
  Future<ResultatEnvoi> envoyer(SaisieCloture saisie) {
    final id = saisie.interventionId;
    final existant = _envois[id];
    if (existant != null) return existant;
    final envoi = _envoyer(saisie).whenComplete(() {
      _envois.remove(id);
      if (hasListeners) notifyListeners();
    });
    _envois[id] = envoi;
    notifyListeners();
    return envoi;
  }

  Future<ResultatEnvoi> _envoyer(SaisieCloture saisie) async {
    _serveurInjoignable = false;
    try {
      await _saisies.chargerPhotos(saisie);
      final cloture = saisie.versCloture(DateTime.now());

      final ApiException echec;
      try {
        await _interventions.cloturer(saisie.interventionId, cloture);
        return await _terminer(saisie);
      } on SessionExpireeException {
        rethrow;
      } on ApiException catch (e) {
        echec = e;
      }

      // La réponse a pu se perdre (cette fois ou la précédente) alors que le
      // serveur a bien enregistré la clôture : on lui demande l'état réel.
      InterventionDetail? enregistre;
      var etatInconnu = echec is ReseauException;
      try {
        enregistre = await _interventions.detail(saisie.interventionId);
      } on SessionExpireeException {
        rethrow;
      } on ReseauException {
        etatInconnu = true;
      } on ApiException {
        // Intervention supprimée ou réassignée : le refus d'origine l'explique.
      }

      final dejaCloturee = enregistre != null && enregistre.intervention.estRealisee;
      if (dejaCloturee && enregistre.correspondA(cloture)) return await _terminer(saisie);

      if (!dejaCloturee) {
        // Sans code HTTP : réponse illisible (portail Wi-Fi…), donc temporaire.
        final temporaire = etatInconnu || (echec.statutHttp ?? 500) >= 500;
        if (temporaire) {
          _serveurInjoignable = etatInconnu;
          return await _garder(saisie, echec.message);
        }
      }
      await _saisies.passer(
        saisie,
        EtatSaisie.refusee,
        message: dejaCloturee
            ? 'Cette intervention était déjà clôturée avec un autre contenu.'
            : echec.message,
      );
      return ResultatEnvoi.refusee;
    } on SessionExpireeException catch (e) {
      // Retour à l'écran de connexion ; envoi après la reconnexion.
      _serveurInjoignable = true;
      return _garder(saisie, e.message);
    } catch (_) {
      return _garder(saisie, 'La clôture n’a pas pu être préparée pour l’envoi.');
    }
  }

  Future<ResultatEnvoi> _terminer(SaisieCloture saisie) async {
    await _saisies.supprimer(saisie);
    if (!_envoyees.isClosed) _envoyees.add(saisie);
    return ResultatEnvoi.envoyee;
  }

  Future<ResultatEnvoi> _garder(SaisieCloture saisie, String raison) async {
    if (saisie.message != raison || !saisie.surTelephone) {
      await _saisies.passer(saisie, EtatSaisie.enAttente, message: raison);
    }
    return ResultatEnvoi.enAttente;
  }
}
