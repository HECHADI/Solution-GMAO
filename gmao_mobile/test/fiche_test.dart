import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmao_mobile/main.dart';
import 'package:gmao_mobile/models/intervention.dart';
import 'package:gmao_mobile/services/services.dart';
import 'package:gmao_mobile/services/session_manager.dart';
import 'package:http/http.dart' as http;
import 'package:signature/signature.dart';

import 'support.dart';

const _boutonCloturer = "Clôturer l'intervention";

void main() {
  late AppServices services;
  late StockageMemoire telephone;
  setUp(() => telephone = StockageMemoire());

  /// Ouvre l'application puis la fiche de [titre]. Écran haut : toute la fiche
  /// est visible sans défiler.
  Future<void> ouvrirFiche(
    WidgetTester tester,
    FauxBackend backend, {
    String titre = 'Pompe',
    Size taille = const Size(360, 2600),
  }) async {
    tester.view.physicalSize = taille;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    services = AppServices(
      stockage: telephone,
      store: SessionStoreMemoire(token: jwtValide(), utilisateur: bob()),
      client: backend.client,
      urlServeur: 'http://serveur-test:8080',
    );
    await tester.pumpWidget(GmaoApp(services: services));
    await tester.pumpAndSettle();
    await tester.tap(find.text(titre));
    await tester.pumpAndSettle();
    expect(find.text("Détails de l'intervention"), findsOneWidget);
  }

  Future<void> signer(WidgetTester tester) async {
    await tester.timedDrag(
      find.byType(Signature),
      const Offset(80, 30),
      const Duration(milliseconds: 200),
    );
    await tester.pump();
  }

  /// Appuie sur Clôturer et attend la confirmation (l'image de la signature
  /// est produite par le moteur graphique, hors du temps simulé).
  Future<void> demanderCloture(WidgetTester tester) async {
    await tester.tap(find.text(_boutonCloturer));
    for (var i = 0; i < 50 && find.byType(AlertDialog).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text("Clôturer l'intervention ?"), findsOneWidget);
  }

  Future<void> remplirEtConfirmer(WidgetTester tester, {String texte = 'Joint remplacé'}) async {
    await tester.enterText(find.byType(TextFormField), texte);
    await signer(tester);
    await demanderCloture(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Clôturer'));
  }

  int envois(FauxBackend b) => b.clotures.length;

  group('fiche', () {
    testWidgets("informations et historique réel de l'équipement", (tester) async {
      final backend = FauxBackend([
        inter(7, 'Pompe', statut: 'EN_COURS')..['description'] = 'Fuite au joint principal',
      ]);
      backend.detail = {
        'historique': [
          {
            'id': 3,
            'titre': 'Vidange annuelle',
            'type': 'PREVENTIF',
            'date': '2026-03-05T10:00:00',
            'technicienNom': 'Clara Petit',
            'compteRendu': 'Huile changée',
          },
        ],
      };
      await ouvrirFiche(tester, backend);

      expect(find.text('Fuite au joint principal'), findsOneWidget);
      expect(find.text('Compresseur A1'), findsOneWidget);
      expect(find.text('Usine Nord'), findsOneWidget);

      await tester.tap(find.text("Historique de l'équipement (1)"));
      await tester.pumpAndSettle();
      expect(find.text('Vidange annuelle'), findsOneWidget);
      expect(find.text('05/03/2026 · Clara Petit'), findsOneWidget);
      expect(find.text('Huile changée'), findsOneWidget);
    });

    testWidgets('fiche complète injoignable : formulaire utilisable, Réessayer', (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      await ouvrirFiche(tester, backend);
      backend.horsReseau = true;
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pompe'));
      await tester.pumpAndSettle();
      expect(find.text(_boutonCloturer), findsOneWidget);

      await tester.tap(find.text("Historique de l'équipement"));
      await tester.pumpAndSettle();
      expect(find.textContaining('Impossible de joindre le serveur'), findsWidgets);

      backend.horsReseau = false;
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(find.text('Aucune intervention réalisée sur cet équipement.'), findsOneWidget);
    });

    testWidgets('intervention réalisée : ce qui a été enregistré, sans formulaire', (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'REALISE')]);
      backend.detail = {
        'compteRendu': 'Joint remplacé',
        'checklist': [
          {'libelle': 'Consignation', 'fait': true},
          {'libelle': 'Nettoyage', 'fait': false},
        ],
        'signaturePresente': true,
        'nombrePhotos': 2,
        'piecesUtilisees': [
          {'pieceId': 1, 'reference': 'JT-20', 'nom': 'Joint torique', 'quantite': 3},
        ],
      };
      await ouvrirFiche(tester, backend);

      expect(find.text('Joint remplacé'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Non fait')), findsOneWidget);
      expect(find.text('Joint torique'), findsOneWidget);
      expect(find.text('× 3'), findsOneWidget);
      expect(find.text('2 photos enregistrées'), findsOneWidget);
      expect(find.text('Signature du client enregistrée'), findsOneWidget);
      expect(find.text(_boutonCloturer), findsNothing);
    });
  });

  group('clôture', () {
    testWidgets('compte rendu puis signature obligatoires, rien n\'est envoyé', (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      // Écran normal : le champ manquant doit revenir à l'écran.
      await ouvrirFiche(tester, backend, taille: const Size(360, 700));

      await tester.ensureVisible(find.text(_boutonCloturer));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_boutonCloturer));
      await tester.pumpAndSettle();
      expect(find.text('Le compte rendu est obligatoire.'), findsWidgets);
      expect(tester.getTopLeft(find.byType(TextFormField)).dy, inInclusiveRange(56, 600));

      await tester.enterText(find.byType(TextFormField), 'Fait');
      await tester.pumpAndSettle(const Duration(seconds: 5)); // message précédent parti
      await tester.ensureVisible(find.text(_boutonCloturer));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_boutonCloturer));
      await tester.pumpAndSettle();
      expect(find.text('Veuillez faire signer le client pour clôturer.'), findsOneWidget);
      expect(envois(backend), 0);
    });

    testWidgets('succès : pièces envoyées, message, retour à la liste à jour', (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      backend.stock = [
        {'pieceId': 5, 'pieceNom': 'Joint', 'pieceReference': 'JT-1', 'quantite': 4},
      ];
      await ouvrirFiche(tester, backend);
      await tester.tap(find.text('Nettoyage de la zone de travail'));
      await tester.tap(find.text('Ajouter une pièce du véhicule'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('4 en stock'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ajouter une unité'));
      await tester.pump();

      await remplirEtConfirmer(tester, texte: '  Joint remplacé  ');
      await tester.pumpAndSettle();

      expect(envois(backend), 1);
      final corps = backend.clotures.single;
      expect(corps['compteRendu'], 'Joint remplacé');
      expect(corps['signatureBase64'], startsWith('iVBORw0KGgo')); // PNG
      expect(corps['pieces'], [{'pieceId': 5, 'quantite': 2}]);
      expect((corps['checklist'] as List).last, {
        'libelle': 'Nettoyage de la zone de travail',
        'fait': true,
      });
      expect(find.text('Intervention clôturée avec succès : Pompe'), findsOneWidget);
      expect(find.text('Terminées (1)'), findsOneWidget);
    });

    testWidgets("un seul envoi ; retour à la liste possible sans attendre", (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      final attente = Completer<void>();
      backend.cloturer = (id, corps) async {
        await attente.future;
        return backend.enregistrerCloture(id, corps);
      };
      await ouvrirFiche(tester, backend);
      await remplirEtConfirmer(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Envoi de la clôture…'), findsOneWidget);
      expect(find.text(_boutonCloturer), findsNothing);

      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text("1 clôture en attente d'envoi"), findsOneWidget);
      expect(find.text('Clôture à envoyer'), findsOneWidget);

      attente.complete();
      await tester.pumpAndSettle();
      expect(envois(backend), 1);
      expect(find.text('Intervention clôturée avec succès : Pompe'), findsOneWidget);
      expect(find.text('Terminées (1)'), findsOneWidget);
      expect(find.text("1 clôture en attente d'envoi"), findsNothing);
    });

    testWidgets('réponse perdue mais clôture enregistrée : succès', (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      backend.cloturer = (id, corps) async {
        backend.enregistrerCloture(id, corps);
        throw http.ClientException('connexion coupée');
      };
      await ouvrirFiche(tester, backend);
      await remplirEtConfirmer(tester);
      await tester.pumpAndSettle();

      expect(envois(backend), 1);
      expect(find.text('Intervention clôturée avec succès : Pompe'), findsOneWidget);
      expect(find.text('Terminées (1)'), findsOneWidget);
    });

    testWidgets('réseau coupé : gardée sur le téléphone, puis envoyée une seule fois',
        (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      backend.cloturer = (id, corps) async {
        // 1er envoi enregistré, mais ni la réponse ni la vérification n'arrivent.
        backend.horsReseau = true;
        backend.enregistrerCloture(id, corps);
        throw http.ClientException('connexion coupée');
      };
      await ouvrirFiche(tester, backend);
      await remplirEtConfirmer(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Clôture enregistrée sur ton téléphone'), findsOneWidget);
      expect(find.text("1 clôture en attente d'envoi"), findsOneWidget);

      backend
        ..horsReseau = false
        ..cloturer = null; // le backend répondra « déjà clôturée »
      await tester.tap(find.text('Envoyer'));
      await tester.pumpAndSettle();
      expect(envois(backend), 2);
      expect(find.text('Intervention clôturée avec succès : Pompe'), findsOneWidget);
      expect(find.textContaining('refusée'), findsNothing);
      expect(find.text('Terminées (1)'), findsOneWidget);
    });

    testWidgets('clôturée ailleurs avec un autre contenu : rien n\'est perdu', (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      await ouvrirFiche(tester, backend);
      backend.interventions.single['statut'] = 'REALISE';
      backend.detail = {'compteRendu': 'Saisi sur un autre téléphone'};
      await remplirEtConfirmer(tester);
      await tester.pumpAndSettle();

      expect(find.textContaining('était déjà clôturée'), findsWidgets);
      expect(find.text('Saisi sur un autre téléphone'), findsOneWidget);
      expect(find.text('Joint remplacé'), findsOneWidget); // ce qu'il avait écrit
      expect(find.text(_boutonCloturer), findsNothing);

      await tester.tap(find.text('Supprimer ma saisie'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
      await tester.pumpAndSettle();
      expect(find.text('Clôture refusée'), findsNothing);
      expect(telephone.valeurs.keys.where((c) => c.startsWith('saisie/')), isEmpty);
    });

    testWidgets('refus : message du backend, saisie intacte', (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      backend.cloturer =
          (id, corps) async => FauxBackend.reponse({'message': 'La photo n°1 est vide.'}, 400);
      await ouvrirFiche(tester, backend);
      await remplirEtConfirmer(tester);
      await tester.pumpAndSettle();

      expect(find.text('La photo n°1 est vide.'), findsWidgets);
      expect(find.text('Joint remplacé'), findsOneWidget);

      // Corrigée puis acceptée, sans refaire signer.
      backend.cloturer = null;
      await demanderCloture(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Clôturer'));
      await tester.pumpAndSettle();
      expect(find.text('Intervention clôturée avec succès : Pompe'), findsOneWidget);
    });
  });

  group('saisie conservée', () {
    testWidgets('après un retour à la liste, signature comprise', (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      await ouvrirFiche(tester, backend);
      expect(find.textContaining('Ta saisie précédente'), findsNothing);
      await tester.enterText(find.byType(TextFormField), 'À moitié rédigé');
      await signer(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pompe'));
      await tester.pumpAndSettle();

      expect(find.text('À moitié rédigé'), findsOneWidget);
      expect(find.textContaining('Ta saisie précédente'), findsOneWidget);
      await demanderCloture(tester); // la signature n'est pas redemandée
    });

    testWidgets("même si l'application est fermée", (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      await ouvrirFiche(tester, backend);
      await tester.enterText(find.byType(TextFormField), 'Avant la fermeture');
      await tester.tap(find.text('Nettoyage de la zone de travail'));
      await signer(tester);
      await tester.pumpWidget(const SizedBox()); // application arrêtée
      await tester.pumpAndSettle();

      await ouvrirFiche(tester, backend);
      expect(find.text('Avant la fermeture'), findsOneWidget);
      final saisie = await services.saisies.ouvrir(Intervention.fromJson(inter(7, 'Pompe')));
      expect(saisie.checklist.last.fait, isTrue);
      expect(saisie.signature, isNotEmpty);
    });

    testWidgets('après une session expirée pendant la clôture', (tester) async {
      final backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS')]);
      backend.cloturer =
          (id, corps) async => FauxBackend.reponse({'message': 'Session expirée.'}, 401);
      await ouvrirFiche(tester, backend);
      await remplirEtConfirmer(tester);
      await tester.pumpAndSettle();
      expect(services.session.etat, EtatSession.deconnecte);
      expect(find.text('Session expirée.'), findsOneWidget);

      // Toujours sur le téléphone, prête à partir après la reconnexion.
      expect(telephone.valeurs['saisie/2/7'], contains('"etat":"enAttente"'));
      expect(services.saisies.enAttente, isEmpty); // invisible une fois déconnecté
    });
  });

  testWidgets('gros caractères sur petit écran : aucun débordement', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final backend = FauxBackend([inter(7, 'Pompe')]);
    backend.stock = [
      {'pieceId': 5, 'pieceNom': 'Joint torique 20 mm', 'pieceReference': 'JT-1', 'quantite': 4},
    ];
    await ouvrirFiche(tester, backend, taille: const Size(360, 4000));
    await tester.tap(find.text('Ajouter une pièce du véhicule'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4 en stock'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
