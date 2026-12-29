import 'package:flutter_test/flutter_test.dart';
import 'package:gmao_mobile/config/api_config.dart';

void main() {
  group('ApiConfig.uri — préfixe /api', () {
    test('ajoute /api devant chaque route', () {
      expect(
        ApiConfig.uri('/auth/login', serveur: 'http://localhost:8080').toString(),
        'http://localhost:8080/api/auth/login',
      );
    });

    test('ne double pas /api si la route ou le serveur le contient déjà', () {
      expect(
        ApiConfig.uri('/api/auth/me', serveur: 'http://localhost:8080').toString(),
        'http://localhost:8080/api/auth/me',
      );
      expect(
        ApiConfig.uri('/auth/me', serveur: 'http://10.0.2.2:8080/api/').toString(),
        'http://10.0.2.2:8080/api/auth/me',
      );
    });

    test('accepte une route sans « / » initial', () {
      expect(
        ApiConfig.uri('interventions/3/cloturer', serveur: 'http://192.168.1.42:8080')
            .toString(),
        'http://192.168.1.42:8080/api/interventions/3/cloturer',
      );
    });

    test('toutes les routes de l\'application finissent sous /api', () {
      for (final route in ApiRoutes.toutes()) {
        expect(route.startsWith('/api'), isFalse,
            reason: '$route : le préfixe est ajouté par ApiConfig.uri');
        final uri = ApiConfig.uri(route, serveur: 'http://localhost:8080');
        expect(uri.path.startsWith('/api/'), isTrue, reason: uri.toString());
        expect(uri.path.startsWith('/api/api'), isFalse, reason: uri.toString());
      }
    });

    test('adresse par défaut sans /api final', () {
      expect(ApiConfig.urlServeur.endsWith('/api'), isFalse);
      expect(ApiConfig.urlServeur.endsWith('/'), isFalse);
    });
  });

  test('routes attendues par le backend', () {
    expect(ApiRoutes.connexion, '/auth/login');
    expect(ApiRoutes.utilisateurCourant, '/auth/me');
    expect(ApiRoutes.interventionsTechnicien(2), '/interventions/technicien/2');
    expect(ApiRoutes.demarrerIntervention(5), '/interventions/5/demarrer');
    expect(ApiRoutes.cloturerIntervention(5), '/interventions/5/cloturer');
    expect(ApiRoutes.stockVehicule(2), '/stock/vehicules/technicien/2');
  });
}
