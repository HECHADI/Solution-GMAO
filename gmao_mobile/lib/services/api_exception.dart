/// Erreurs renvoyées par la couche réseau. [message] est TOUJOURS un texte
/// affichable tel quel à l'utilisateur : le champ {"message": "..."} du
/// backend quand il existe, sinon un texte clair en français (jamais un
/// « Erreur 500 » brut).
class ApiException implements Exception {
  const ApiException(this.message, {this.statutHttp});

  final String message;

  /// Code HTTP de la réponse, null si le serveur n'a pas répondu.
  final int? statutHttp;

  @override
  String toString() => message;
}

/// Token absent, expiré ou refusé (401) : l'utilisateur doit se reconnecter.
class SessionExpireeException extends ApiException {
  const SessionExpireeException([super.message = messageSessionExpiree])
      : super(statutHttp: 401);
}

/// Pas de réponse du serveur (pas de réseau, serveur arrêté, délai dépassé).
class ReseauException extends ApiException {
  const ReseauException([super.message = messageReseau]);
}

/// Compte connecté mais non autorisé sur l'application mobile (manager).
class AccesRefuseException extends ApiException {
  const AccesRefuseException(super.message) : super(statutHttp: 403);
}

const String messageSessionExpiree = 'Session expirée. Veuillez vous reconnecter.';
const String messageReseau =
    'Impossible de joindre le serveur. Vérifie ta connexion réseau puis réessaie.';
const String messageDelaiDepasse =
    'Le serveur met trop de temps à répondre. Vérifie ta connexion puis réessaie.';
const String messageReserveTechniciens = 'Application réservée aux techniciens';

/// Texte à afficher pour n'importe quelle erreur attrapée dans un écran.
String messageErreur(Object erreur) {
  if (erreur is ApiException) return erreur.message;
  return 'Une erreur inattendue est survenue.';
}
