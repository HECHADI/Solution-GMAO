import 'dart:convert';

import 'stockage_local.dart';

/// Dernière réponse du serveur gardée sur le téléphone.
class ReponseEnCache {
  const ReponseEnCache(this.lignes, this.recueLe);

  final List<Map<String, dynamic>> lignes;
  final DateTime recueLe;
}

/// Copie des listes utiles sans réseau : planning et stock du véhicule.
///
/// C'est un confort : une erreur de stockage n'empêche jamais l'application de
/// fonctionner, elle est donc ignorée ici.
class CacheLocal {
  CacheLocal(this._stockage);

  static const String planning = 'planning';
  static const String stock = 'stock';
  static const String _prefixe = 'cache/';

  final StockageLocal _stockage;

  static String _cle(String nom, int technicienId) => '$_prefixe$nom/$technicienId';

  Future<void> enregistrer(String nom, int technicienId, List<dynamic> lignes) async {
    try {
      await _stockage.ecrire({
        _cle(nom, technicienId): jsonEncode({
          'recueLe': DateTime.now().toIso8601String(),
          'lignes': lignes,
        }),
      });
    } catch (_) {}
  }

  Future<ReponseEnCache?> lire(String nom, int technicienId) async {
    try {
      final texte = await _stockage.lire(_cle(nom, technicienId));
      if (texte is! String) return null;
      final json = jsonDecode(texte) as Map<String, dynamic>;
      return ReponseEnCache(
        (json['lignes'] as List).whereType<Map<String, dynamic>>().toList(),
        DateTime.parse(json['recueLe'] as String),
      );
    } catch (_) {
      return null; // absent ou illisible
    }
  }

  /// À la déconnexion : les données des clients ne restent pas sur le téléphone.
  Future<void> vider() async {
    try {
      await _stockage.supprimer(await _stockage.cles(_prefixe));
    } catch (_) {}
  }
}
