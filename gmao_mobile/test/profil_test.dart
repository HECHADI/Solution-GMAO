import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmao_mobile/main.dart';
import 'package:gmao_mobile/services/services.dart';

import 'support.dart';

void main() {
  late StockageMemoire telephone;
  setUp(() => telephone = StockageMemoire());

  Future<void> ouvrirProfil(WidgetTester tester) async {
    await tester.pumpWidget(GmaoApp(
      key: UniqueKey(),
      services: AppServices(
        stockage: telephone,
        store: SessionStoreMemoire(token: jwtValide(), utilisateur: bob()),
        client: FauxBackend([]).client,
        urlServeur: 'http://serveur-test:8080',
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mon profil'));
    await tester.pumpAndSettle();
  }

  Brightness luminosite(WidgetTester tester) =>
      Theme.of(tester.element(find.text('Mon profil'))).brightness;

  testWidgets('nom, rôle, email et déconnexion', (tester) async {
    await ouvrirProfil(tester);
    expect(find.text('Bob Dupont'), findsOneWidget);
    expect(find.text('BD'), findsOneWidget);
    expect(find.text('Technicien'), findsOneWidget);
    expect(find.text('bob@gmao.fr'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Se déconnecter'), 100);
    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Mon profil'), findsNothing);
  });

  testWidgets('thème : suit le téléphone, puis le choix, gardé après fermeture', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await ouvrirProfil(tester);
    expect(luminosite(tester), Brightness.dark);

    await tester.tap(find.text('Clair'));
    await tester.pumpAndSettle();
    expect(luminosite(tester), Brightness.light);

    await ouvrirProfil(tester); // application rouverte
    expect(luminosite(tester), Brightness.light);
  });

  testWidgets('textes intégrés de Flutter en français', (tester) async {
    await ouvrirProfil(tester);
    expect(find.byTooltip('Retour'), findsOneWidget);
  });
}
