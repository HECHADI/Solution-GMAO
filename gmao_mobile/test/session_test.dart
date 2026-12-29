import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gmao_mobile/services/api_exception.dart';
import 'package:gmao_mobile/services/services.dart';
import 'package:gmao_mobile/services/session_manager.dart';

import 'support.dart';

void main() {
  AppServices services(SessionStoreMemoire store, MockClient client) =>
      AppServices(store: store, stockage: StockageMemoire(), client: client, urlServeur: 'http://serveur-test:8080');

  test('connexion technicien : token et utilisateur enregistrés', () async {
    final store = SessionStoreMemoire();
    final s = services(store, MockClient((requete) async {
      expect(requete.url.path, '/api/auth/login');
      expect(jsonDecode(requete.body), {'email': 'bob@gmao.fr', 'motDePasse': 'Password123'});
      return http.Response.bytes(
          corpsJson({'token': jwtValide(), 'utilisateur': jsonUtilisateur()}), 200);
    }));

    await s.session.connecter('bob@gmao.fr', 'Password123');

    expect(s.session.etat, EtatSession.connecte);
    expect(s.session.utilisateur?.nom, 'Bob Dupont');
    expect(store.token, isNotNull);
  });

  test('connexion manager : « Application réservée aux techniciens », rien enregistré', () async {
    final store = SessionStoreMemoire();
    final s = services(store, MockClient((_) async => http.Response.bytes(
        corpsJson({'token': jwtValide(), 'utilisateur': jsonUtilisateur(id: 1, role: 'MANAGER')}),
        200)));

    await expectLater(
      s.session.connecter('alice@gmao.fr', 'Password123'),
      throwsA(isA<AccesRefuseException>()
          .having((e) => e.message, 'message', 'Application réservée aux techniciens')),
    );
    expect(s.session.etat, isNot(EtatSession.connecte));
    expect(store.token, isNull);
  });

  test('démarrage avec un token expiré : retour au login, « Session expirée »', () async {
    final store = SessionStoreMemoire(token: jwtExpire(), utilisateur: bob());
    final s = services(store, MockClient((_) async => fail('aucun appel attendu')));

    await s.session.restaurer();

    expect(s.session.etat, EtatSession.deconnecte);
    expect(s.session.message, startsWith('Session expirée'));
    expect(store.token, isNull);
  });

  test('démarrage hors ligne avec un token valide : session rouverte depuis le cache', () async {
    final store = SessionStoreMemoire(token: jwtValide(), utilisateur: bob());
    final s = services(store, MockClient((_) async => throw http.ClientException('hors ligne')));

    await s.session.restaurer();

    expect(s.session.etat, EtatSession.connecte);
    expect(s.session.horsLigne, isTrue);
    expect(s.session.utilisateur?.email, 'bob@gmao.fr');
  });

  test('démarrage avec un compte devenu manager : refusé avec le message', () async {
    final store = SessionStoreMemoire(token: jwtValide(), utilisateur: bob());
    final s = services(store, MockClient((_) async =>
        http.Response.bytes(corpsJson(jsonUtilisateur(id: 1, role: 'MANAGER')), 200)));

    await s.session.restaurer();

    expect(s.session.etat, EtatSession.deconnecte);
    expect(s.session.message, 'Application réservée aux techniciens');
  });

  test('401 pendant l\'utilisation : déconnexion avec le message du backend', () async {
    final store = SessionStoreMemoire(token: jwtValide(), utilisateur: bob());
    var appel = 0;
    final s = services(store, MockClient((_) async {
      appel++;
      if (appel == 1) return http.Response.bytes(corpsJson(jsonUtilisateur()), 200);
      return http.Response.bytes(
          corpsJson({'message': 'Session expirée. Veuillez vous reconnecter.'}), 401);
    }));
    await s.session.restaurer();
    expect(s.session.etat, EtatSession.connecte);

    await expectLater(s.interventions.mesInterventions(2), throwsA(isA<SessionExpireeException>()));
    await Future<void>.delayed(Duration.zero);

    expect(s.session.etat, EtatSession.deconnecte);
    expect(s.session.message, 'Session expirée. Veuillez vous reconnecter.');
    expect(store.token, isNull);
  });
}
