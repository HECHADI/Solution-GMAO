import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gmao_mobile/main.dart';
import 'package:gmao_mobile/services/services.dart';

import 'support.dart';

void main() {
  AppServices services(SessionStoreMemoire store, MockClient client) =>
      AppServices(store: store, stockage: StockageMemoire(), client: client, urlServeur: 'http://serveur-test:8080');

  testWidgets('Affichage initial : chargement puis écran de connexion', (tester) async {
    await tester.pumpWidget(GmaoApp(
      services: services(SessionStoreMemoire(), MockClient((_) async => http.Response('', 500))),
    ));

    // Pendant la vérification de la session (AuthGate)
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets('Compte manager : message « Application réservée aux techniciens »', (tester) async {
    await tester.pumpWidget(GmaoApp(
      services: services(
        SessionStoreMemoire(),
        MockClient((_) async => http.Response.bytes(
            corpsJson({'token': jwtValide(), 'utilisateur': jsonUtilisateur(id: 1, role: 'MANAGER')}),
            200)),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'alice@gmao.fr');
    await tester.enterText(find.byType(TextFormField).at(1), 'Password123');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();

    expect(find.text('Application réservée aux techniciens'), findsOneWidget);
    expect(find.text('Mes interventions'), findsNothing);
  });

  testWidgets('Token expiré au démarrage : login avec « Session expirée »', (tester) async {
    await tester.pumpWidget(GmaoApp(
      services: services(
        SessionStoreMemoire(token: jwtExpire(), utilisateur: bob()),
        MockClient((_) async => http.Response('', 500)),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Session expirée'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets('Technicien connecté : liste chargée depuis /api', (tester) async {
    final chemins = <String>[];
    await tester.pumpWidget(GmaoApp(
      services: services(
        SessionStoreMemoire(token: jwtValide(), utilisateur: bob()),
        MockClient((requete) async {
          chemins.add(requete.url.path);
          if (requete.url.path == '/api/auth/me') {
            return http.Response.bytes(corpsJson(jsonUtilisateur()), 200);
          }
          return http.Response.bytes(
            corpsJson([
              {
                'id': 5,
                'titre': 'Contrôle pompe',
                'statut': 'A_FAIRE',
                'type': 'CURATIF',
                'dateDebut': '2026-12-20T08:00:00',
                'siteNom': 'Usine Nord',
                'clientNom': 'Acme',
              },
            ]),
            200,
          );
        }),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Contrôle pompe'), findsOneWidget);
    expect(chemins, [
      '/api/auth/me',
      '/api/interventions/technicien/2',
      '/api/stock/vehicules/technicien/2', // gardé pour clôturer sans réseau
    ]);
  });
}
