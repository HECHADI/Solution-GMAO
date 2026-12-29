import 'package:flutter/foundation.dart';

/// Configuration de connexion au backend Spring Boot.
///
/// L'adresse du serveur (SANS /api) se choisit au lancement, sans modifier
/// le code :
///
///   flutter run -d chrome --web-port=5000
///       → http://localhost:8080 (par défaut sur le web)
///   flutter run -d emulator-5554
///       → http://10.0.2.2:8080 (par défaut sur Android : alias de la
///         machine hôte vu depuis l'émulateur)
///   flutter run --dart-define=API_URL=http://192.168.1.42:8080
///       → téléphone réel : IP du PC sur le même Wi-Fi (ipconfig)
///
/// Le préfixe /api est ajouté UNE SEULE FOIS, ici, par [ApiConfig.uri] :
/// tous les appels réseau passent par cette méthode (voir ApiClient) et les
/// chemins de [ApiRoutes] ne contiennent jamais /api. Un test
/// (test/api_config_test.dart) vérifie que chaque route finit bien sous /api.
class ApiConfig {
  ApiConfig._();

  /// Préfixe de toutes les routes du backend. Ne jamais le retirer.
  static const String prefixeApi = '/api';

  /// Valeur passée par --dart-define=API_URL=... (vide si absente).
  static const String _urlDefinie = String.fromEnvironment('API_URL');

  /// Délai maximum d'une requête simple (liste, connexion, démarrage).
  static const Duration delaiRequete = Duration(seconds: 20);

  /// Délai maximum de l'envoi d'une clôture (photos en base64, réseau mobile).
  static const Duration delaiEnvoi = Duration(seconds: 90);

  /// Adresse du serveur, sans /api ni « / » final.
  static String get urlServeur =>
      normaliserUrlServeur(_urlDefinie.isNotEmpty ? _urlDefinie : _urlParDefaut());

  static String _urlParDefaut() {
    if (kIsWeb) return 'http://localhost:8080';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  /// Enlève les « / » finaux et un éventuel /api final (le préfixe est
  /// ajouté par [uri], il ne doit pas apparaître deux fois).
  @visibleForTesting
  static String normaliserUrlServeur(String url) {
    var resultat = url.trim();
    while (resultat.endsWith('/')) {
      resultat = resultat.substring(0, resultat.length - 1);
    }
    if (resultat.endsWith(prefixeApi)) {
      resultat = resultat.substring(0, resultat.length - prefixeApi.length);
    }
    return resultat;
  }

  /// URL complète d'une route du backend : serveur + /api + chemin.
  ///
  /// [chemin] commence par « / » (ex : '/auth/login'). S'il commence déjà par
  /// /api, le préfixe n'est pas doublé.
  static Uri uri(String chemin, {String? serveur}) {
    var c = chemin.trim();
    if (!c.startsWith('/')) c = '/$c';
    if (c == prefixeApi || c.startsWith('$prefixeApi/')) {
      c = c.substring(prefixeApi.length);
    }
    final base = serveur != null ? normaliserUrlServeur(serveur) : urlServeur;
    return Uri.parse('$base$prefixeApi$c');
  }
}

/// Toutes les routes du backend utilisées par l'application, SANS le
/// préfixe /api (ajouté par [ApiConfig.uri]).
class ApiRoutes {
  ApiRoutes._();

  static const String connexion = '/auth/login';
  static const String utilisateurCourant = '/auth/me';

  static String interventionsTechnicien(int technicienId) =>
      '/interventions/technicien/$technicienId';
  static String detailIntervention(int interventionId) =>
      '/interventions/$interventionId/detail';
  static String demarrerIntervention(int interventionId) =>
      '/interventions/$interventionId/demarrer';
  static String cloturerIntervention(int interventionId) =>
      '/interventions/$interventionId/cloturer';

  static String stockVehicule(int technicienId) =>
      '/stock/vehicules/technicien/$technicienId';

  /// Liste de contrôle pour les tests (une valeur par route).
  @visibleForTesting
  static List<String> toutes() => [
        connexion,
        utilisateurCourant,
        interventionsTechnicien(1),
        detailIntervention(1),
        demarrerIntervention(1),
        cloturerIntervention(1),
        stockVehicule(1),
      ];
}
