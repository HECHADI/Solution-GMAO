import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gmao_mobile/services/api_client.dart';
import 'package:gmao_mobile/services/api_exception.dart';

import 'support.dart';

void main() {
  const serveur = 'http://serveur-test:8080';

  ApiClient client(MockClient mock, {String? token, void Function(String)? surExpiration}) {
    final jeton = token ?? jwtValide();
    return ApiClient(
      lireToken: () async => jeton,
      client: mock,
      urlServeur: serveur,
      surSessionExpiree: surExpiration,
    );
  }

  test('envoie le token, appelle /api et décode les accents en UTF-8', () async {
    late http.Request recue;
    final api = client(MockClient((requete) async {
      recue = requete;
      // Pas de charset dans Content-Type : le décodage doit quand même être UTF-8
      return http.Response.bytes(corpsJson({'nom': 'Clôture réalisée'}), 200,
          headers: {'content-type': 'application/json'});
    }));

    final donnees = await api.get('/auth/me');

    expect(recue.url.toString(), '$serveur/api/auth/me');
    expect(recue.headers['Authorization'], startsWith('Bearer '));
    expect((donnees as Map)['nom'], 'Clôture réalisée');
  });

  test('POST : corps JSON et Content-Type', () async {
    late http.Request recue;
    final api = client(MockClient((requete) async {
      recue = requete;
      return http.Response('{}', 200);
    }));

    await api.post('/interventions/3/cloturer', corps: {'compteRendu': 'Été'});

    expect(recue.method, 'POST');
    expect(recue.headers['Content-Type'], contains('application/json'));
    expect(jsonDecode(utf8.decode(recue.bodyBytes)), {'compteRendu': 'Été'});
  });

  test('erreur : le message vient du champ "message" du backend', () async {
    final api = client(MockClient((_) async => http.Response.bytes(
        corpsJson({'message': 'Cette intervention est déjà clôturée.'}), 400)));

    await expectLater(
      api.post('/interventions/3/cloturer'),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'Cette intervention est déjà clôturée.')
          .having((e) => e.statutHttp, 'statut', 400)),
    );
  });

  test('erreur 500 sans message : texte clair, jamais « Erreur 500 »', () async {
    final api = client(MockClient((_) async => http.Response('<html>oops</html>', 500)));

    try {
      await api.get('/interventions/technicien/2');
      fail('une ApiException était attendue');
    } on ApiException catch (e) {
      expect(e.message, isNot(contains('500')));
      expect(e.message, isNotEmpty);
    }
  });

  test('401 : prévient la session et lève SessionExpireeException', () async {
    String? messageRecu;
    final api = client(
      MockClient((_) async => http.Response.bytes(
          corpsJson({'message': 'Session expirée. Veuillez vous reconnecter.'}), 401)),
      surExpiration: (m) => messageRecu = m,
    );

    await expectLater(api.get('/auth/me'), throwsA(isA<SessionExpireeException>()));
    expect(messageRecu, 'Session expirée. Veuillez vous reconnecter.');
  });

  test('401 au login (mauvais mot de passe) : message du backend, pas d\'expiration', () async {
    var expiree = false;
    final api = client(
      MockClient((_) async =>
          http.Response.bytes(corpsJson({'message': 'Email ou mot de passe incorrect'}), 401)),
      surExpiration: (_) => expiree = true,
    );

    await expectLater(
      api.post('/auth/login', corps: {}, authentifie: false),
      throwsA(isA<ApiException>()
          .having((e) => e is SessionExpireeException, 'session expirée', isFalse)
          .having((e) => e.message, 'message', 'Email ou mot de passe incorrect')),
    );
    expect(expiree, isFalse);
  });

  test('token expiré : aucune requête envoyée, session expirée', () async {
    var appels = 0;
    String? messageRecu;
    final api = client(
      MockClient((_) async {
        appels++;
        return http.Response('[]', 200);
      }),
      token: jwtExpire(),
      surExpiration: (m) => messageRecu = m,
    );

    await expectLater(api.get('/interventions/technicien/2'),
        throwsA(isA<SessionExpireeException>()));
    expect(appels, 0);
    expect(messageRecu, messageSessionExpiree);
  });

  test('serveur injoignable : ReseauException avec un message clair', () async {
    final api = client(MockClient((_) async => throw http.ClientException('Connection refused')));

    await expectLater(
      api.get('/auth/me'),
      throwsA(isA<ReseauException>().having((e) => e.message, 'message', messageReseau)),
    );
  });

  test('délai dépassé : ReseauException', () async {
    final api = client(MockClient((_) => Completer<http.Response>().future));

    await expectLater(
      api.post('/interventions/1/demarrer', delai: const Duration(milliseconds: 50)),
      throwsA(isA<ReseauException>()
          .having((e) => e.message, 'message', messageDelaiDepasse)),
    );
  });
}
