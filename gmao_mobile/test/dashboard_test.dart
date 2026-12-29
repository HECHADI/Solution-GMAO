import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmao_mobile/main.dart';
import 'package:gmao_mobile/services/services.dart';

import 'support.dart';

void main() {
  final liens = <Uri>[];

  Future<void> ouvrir(WidgetTester tester, FauxBackend backend, {bool attendre = true}) async {
    // Téléphone étroit : révèle les débordements.
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    liens.clear();
    await tester.pumpWidget(GmaoApp(
      services: AppServices(
        stockage: StockageMemoire(),
        store: SessionStoreMemoire(token: jwtValide(), utilisateur: bob()),
        client: backend.client,
        urlServeur: 'http://serveur-test:8080',
        ouvrirLien: (lien) async {
          liens.add(lien);
          return true;
        },
      ),
    ));
    if (attendre) await tester.pumpAndSettle();
  }

  testWidgets('onglets : aujourd\'hui avec les retards, à venir, terminées', (tester) async {
    await ouvrir(
      tester,
      FauxBackend([
        inter(1, 'Après-midi', heure: 14),
        inter(2, 'Matin', heure: 8, statut: 'EN_COURS'),
        inter(3, 'Oubliée', jours: -3),
        inter(4, 'Demain', jours: 1),
        inter(5, 'Faite hier', jours: -1, statut: 'REALISE'),
      ]),
    );

    expect(find.text("Aujourd'hui (3)"), findsOneWidget);
    expect(find.text('En retard (1)'), findsOneWidget);
    expect(find.text('Oubliée'), findsOneWidget);
    expect(find.text('Demain'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Matin')).dy,
      lessThan(tester.getTopLeft(find.text('Après-midi')).dy),
    );
    expect(find.text('12 rue de la Forge, 75001 Paris'), findsWidgets);
    expect(find.text('Compresseur A1'), findsWidgets);
    expect(find.text('Préventif'), findsWidgets);

    await tester.tap(find.text('À venir (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Demain'), findsOneWidget);
    expect(find.text('Démarrer'), findsNothing);
    expect(find.text('Itinéraire'), findsOneWidget);

    await tester.tap(find.text('Terminées (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Faite hier'), findsOneWidget);
    expect(find.text('Itinéraire'), findsNothing);
  });

  testWidgets('liste vide : messages de chaque onglet', (tester) async {
    await ouvrir(tester, FauxBackend([]));
    expect(find.text("Aucune intervention aujourd'hui"), findsOneWidget);
    await tester.tap(find.text('À venir (0)'));
    await tester.pumpAndSettle();
    expect(find.text('Aucune intervention à venir'), findsOneWidget);
    await tester.tap(find.text('Terminées (0)'));
    await tester.pumpAndSettle();
    expect(find.text('Aucune intervention terminée'), findsOneWidget);
  });

  testWidgets('recherche : filtre, compteurs, aucun résultat, effacer', (tester) async {
    await ouvrir(
      tester,
      FauxBackend([inter(1, 'Contrôle pompe'), inter(2, 'Vidange'), inter(3, 'Contrôle', jours: 2)]),
    );

    await tester.enterText(find.byType(TextField), 'controle');
    await tester.pumpAndSettle();
    expect(find.text('Contrôle pompe'), findsOneWidget);
    expect(find.text('Vidange'), findsNothing);
    expect(find.text('À venir (1)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Aucun résultat pour « zzz »'), findsOneWidget);

    await tester.tap(find.byTooltip('Effacer la recherche'));
    await tester.pumpAndSettle();
    expect(find.text('Vidange'), findsOneWidget);
  });

  testWidgets('Démarrer : EN COURS, message, un seul envoi malgré deux appuis', (tester) async {
    final backend = FauxBackend([inter(7, 'Pompe')]);
    final attente = Completer<void>();
    backend.demarrer = (id) async {
      await attente.future;
      backend.interventions.single['statut'] = 'EN_COURS';
      return FauxBackend.reponse(backend.interventions.single);
    };
    await ouvrir(tester, backend);

    await tester.tap(find.text('Démarrer'));
    await tester.pump();
    await tester.tap(find.text('Démarrer'), warnIfMissed: false);
    await tester.pump();
    attente.complete();
    await tester.pumpAndSettle();

    expect(backend.appels.where((a) => a.endsWith('/demarrer')),
        ['POST /api/interventions/7/demarrer']);
    expect(find.text('EN COURS'), findsOneWidget);
    expect(find.text('Démarrer'), findsNothing);
    expect(find.text('Intervention démarrée.'), findsOneWidget);
    // Le bouton n'ouvre pas la fiche.
    expect(find.text("Détails de l'intervention"), findsNothing);
  });

  testWidgets('Démarrer refusé : message du backend et liste rechargée', (tester) async {
    final backend = FauxBackend([inter(7, 'Pompe')]);
    backend.demarrer = (id) async {
      backend.interventions.single['statut'] = 'EN_COURS'; // démarrée ailleurs
      return FauxBackend.reponse({'message': 'Cette intervention est déjà en cours.'}, 400);
    };
    await ouvrir(tester, backend);

    await tester.tap(find.text('Démarrer'));
    await tester.pumpAndSettle();

    expect(find.text('Cette intervention est déjà en cours.'), findsOneWidget);
    expect(find.text('EN COURS'), findsOneWidget);
  });

  testWidgets('Itinéraire : ouvre les coordonnées du site', (tester) async {
    await ouvrir(tester, FauxBackend([inter(1, 'Pompe')]));
    await tester.tap(find.text('Itinéraire'));
    await tester.pumpAndSettle();
    expect(liens.single.queryParameters['destination'], '45.764,4.8357');
  });

  testWidgets('erreur au premier chargement : Réessayer', (tester) async {
    final backend = FauxBackend([inter(1, 'Pompe')])..horsReseau = true;
    await ouvrir(tester, backend);
    expect(find.textContaining('Impossible de joindre le serveur'), findsOneWidget);

    backend.horsReseau = false;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Pompe'), findsOneWidget);
  });

  testWidgets('erreur en tirant pour rafraîchir : la liste reste affichée', (tester) async {
    final backend = FauxBackend([inter(1, 'Pompe')]);
    await ouvrir(tester, backend);

    backend.horsReseau = true;
    await tester.fling(find.text('Pompe'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(backend.appels.where((a) => a.contains('/interventions/technicien/')), hasLength(2));
    expect(find.text('Pompe'), findsOneWidget);
    expect(find.textContaining('Impossible de joindre le serveur'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('gros caractères sur petit écran : aucun débordement', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await ouvrir(
      tester,
      FauxBackend([inter(1, 'Remplacement du filtre à air du compresseur principal', jours: -2)]),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Démarrer'), findsOneWidget);
  });
}
