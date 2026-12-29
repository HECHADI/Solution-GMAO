import 'dart:async';

import '../config/api_config.dart';
import '../models/ligne_stock.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'cache_local.dart';

/// Appels au backend pour le stock embarqué dans le véhicule du technicien.
class StockService {
  StockService(this._api, this._cache);

  final ApiClient _api;
  final CacheLocal _cache;

  /// GET /api/stock/vehicules/technicien/{id}, trié par nom de pièce.
  /// Sans réseau : le dernier stock reçu, pour pouvoir clôturer hors ligne.
  Future<List<LigneStock>> stockVehicule(int technicienId) async {
    List<dynamic> donnees;
    try {
      final reponse = await _api.get(ApiRoutes.stockVehicule(technicienId));
      if (reponse is! List) {
        throw const ApiException('Réponse inattendue du serveur (stock du véhicule).');
      }
      donnees = reponse;
      unawaited(_cache.enregistrer(CacheLocal.stock, technicienId, donnees));
    } on ReseauException {
      final cache = await _cache.lire(CacheLocal.stock, technicienId);
      if (cache == null) rethrow;
      donnees = cache.lignes;
    }
    final lignes = donnees
        .whereType<Map<String, dynamic>>()
        .map(LigneStock.fromJson)
        .toList()
      ..sort((a, b) => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()));
    return lignes;
  }
}
