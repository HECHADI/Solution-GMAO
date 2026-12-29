import '../config/api_config.dart';
import '../models/utilisateur.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'session_store.dart';

/// Connexion, utilisateur courant et déconnexion.
class AuthService {
  AuthService(this._api, this._store);

  final ApiClient _api;
  final SessionStore _store;

  /// POST /api/auth/login. Enregistre le token seulement pour un technicien :
  /// un manager reçoit [AccesRefuseException] (« Application réservée aux
  /// techniciens ») et rien n'est conservé.
  Future<Utilisateur> connecter(String email, String motDePasse) async {
    final donnees = await _api.post(
      ApiRoutes.connexion,
      corps: {'email': email, 'motDePasse': motDePasse},
      authentifie: false,
    );
    if (donnees is! Map<String, dynamic> ||
        donnees['token'] is! String ||
        donnees['utilisateur'] is! Map<String, dynamic>) {
      throw const ApiException('Réponse de connexion inattendue du serveur.');
    }

    final utilisateur = Utilisateur.fromJson(donnees['utilisateur'] as Map<String, dynamic>);
    if (!utilisateur.estTechnicien) {
      throw const AccesRefuseException(messageReserveTechniciens);
    }
    await _store.enregistrer(donnees['token'] as String, utilisateur);
    return utilisateur;
  }

  /// GET /api/auth/me : vérifie le token auprès du serveur et rafraîchit le cache.
  Future<Utilisateur> utilisateurCourant() async {
    final donnees = await _api.get(ApiRoutes.utilisateurCourant);
    if (donnees is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur (utilisateur courant).');
    }
    final utilisateur = Utilisateur.fromJson(donnees);
    await _store.enregistrerUtilisateur(utilisateur);
    return utilisateur;
  }

  Future<void> deconnecter() => _store.effacer();
}
