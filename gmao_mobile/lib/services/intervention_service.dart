import 'dart:async';

import '../config/api_config.dart';
import '../models/cloture_data.dart';
import '../models/intervention.dart';
import '../models/intervention_detail.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'cache_local.dart';

/// Appels au backend pour les interventions du technicien.
class InterventionService {
  InterventionService(this._api, this._cache);

  final ApiClient _api;
  final CacheLocal _cache;

  /// GET /api/interventions/technicien/{id} : toutes les interventions assignées.
  /// La réponse est gardée pour [mesInterventionsHorsLigne].
  Future<List<Intervention>> mesInterventions(int technicienId) async {
    final donnees = await _api.get(ApiRoutes.interventionsTechnicien(technicienId));
    if (donnees is! List) {
      throw const ApiException('Réponse inattendue du serveur (liste des interventions).');
    }
    final interventions =
        donnees.whereType<Map<String, dynamic>>().map(Intervention.fromJson).toList();
    unawaited(_cache.enregistrer(CacheLocal.planning, technicienId, donnees));
    return interventions;
  }

  /// Dernière liste reçue, avec sa date ; null si le téléphone n'en a pas.
  Future<({List<Intervention> interventions, DateTime recueLe})?> mesInterventionsHorsLigne(
    int technicienId,
  ) async {
    final cache = await _cache.lire(CacheLocal.planning, technicienId);
    if (cache == null) return null;
    try {
      return (
        interventions: cache.lignes.map(Intervention.fromJson).toList(),
        recueLe: cache.recueLe,
      );
    } catch (_) {
      return null; // format d'une ancienne version
    }
  }

  /// GET /api/interventions/{id}/detail : fiche complète (clôture enregistrée,
  /// pièces utilisées, historique de l'équipement).
  Future<InterventionDetail> detail(int interventionId) async {
    final donnees = await _api.get(ApiRoutes.detailIntervention(interventionId));
    if (donnees is! Map<String, dynamic> || donnees['intervention'] is! Map<String, dynamic>) {
      throw const ApiException("Réponse inattendue du serveur (détail de l'intervention).");
    }
    return InterventionDetail.fromJson(donnees);
  }

  /// POST /api/interventions/{id}/demarrer : A_FAIRE → EN_COURS.
  Future<Intervention> demarrer(int interventionId) async {
    final donnees = await _api.post(ApiRoutes.demarrerIntervention(interventionId));
    return _intervention(donnees);
  }

  /// POST /api/interventions/{id}/cloturer : compte rendu, signature,
  /// checklist, photos et pièces consommées, en un seul envoi.
  Future<Intervention> cloturer(int interventionId, ClotureData cloture) async {
    final donnees = await _api.post(
      ApiRoutes.cloturerIntervention(interventionId),
      corps: cloture.toJson(),
      delai: ApiConfig.delaiEnvoi,
    );
    return _intervention(donnees);
  }

  static Intervention _intervention(dynamic donnees) {
    if (donnees is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur (intervention).');
    }
    return Intervention.fromJson(donnees);
  }
}
