import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmao_mobile/main.dart';
import 'package:gmao_mobile/services/services.dart';
import 'package:gmao_mobile/theme/theme_gmao.dart';

import 'support.dart';

/// Rapport de contraste WCAG entre deux couleurs opaques.
double contraste(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  group('contraste d\'au moins 4,5', () {
    for (final (nom, theme) in [('clair', ThemeGmao.clair), ('sombre', ThemeGmao.sombre)]) {
      test('thème $nom', () {
        final s = theme.colorScheme;
        final c = theme.extension<CouleursGmao>()!;
        final fond = theme.scaffoldBackgroundColor;
        final textes = {
          'à faire': c.aFaire,
          'en cours': c.enCours,
          'réalisé': c.realise,
          'préventif': c.preventif,
          'curatif': c.curatif,
          'en attente': c.enAttente,
          'danger': c.danger,
          'accent': s.primary,
        };
        textes.forEach((quoi, couleur) {
          expect(contraste(couleur, s.surface), greaterThan(4.5), reason: '$quoi sur carte');
          expect(contraste(couleur, fond), greaterThan(4.5), reason: '$quoi sur fond');
          final pastille = Color.alphaBlend(CouleursGmao.teinte(couleur), s.surface);
          expect(contraste(couleur, pastille), greaterThan(4.5), reason: '$quoi en pastille');
        });
        for (final surface in [s.surface, fond, s.surfaceContainerHigh]) {
          expect(contraste(s.onSurface, surface), greaterThan(7));
          expect(contraste(s.onSurfaceVariant, surface), greaterThan(4.5));
        }
        expect(contraste(theme.appBarTheme.foregroundColor!, theme.appBarTheme.backgroundColor!),
            greaterThan(4.5));
      });
    }

    test('texte blanc des boutons et messages', () {
      for (final fond in [
        CouleursGmao.boutonDemarrer,
        CouleursGmao.boutonValider,
        CouleursGmao.boutonDanger,
        ThemeGmao.clair.colorScheme.primary,
      ]) {
        expect(contraste(Colors.white, fond), greaterThan(4.5));
      }
    });
  });

  test('fonds et accent du web', () {
    expect(ThemeGmao.sombre.scaffoldBackgroundColor, const Color(0xFF0A0F1E));
    expect(ThemeGmao.sombre.colorScheme.surface, const Color(0xFF111827));
    expect(ThemeGmao.clair.inputDecorationTheme.focusedBorder!.borderSide.color,
        const Color(0xFF6366F1));
  });

  test('aucune couleur en dur hors du thème', () {
    // Restent : photo en plein écran, croix sur la photo, signature du PDF.
    final interdit = RegExp(r'Colors\.(?!black|white|transparent)|Color\(0x');
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('theme_gmao')) continue;
      expect(interdit.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });

  group('accessibilité des écrans', () {
    for (final mode in [Brightness.light, Brightness.dark]) {
      testWidgets(mode.name, (tester) async {
        final semantique = tester.ensureSemantics();
        tester.platformDispatcher.platformBrightnessTestValue = mode;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        tester.view.physicalSize = const Size(390, 1900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        Future<void> verifier(String ecran) async {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: ecran);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: ecran);
          await expectLater(tester, meetsGuideline(textContrastGuideline), reason: ecran);
          // Rien sous 13 px, avant l'agrandissement choisi sur le téléphone.
          for (final texte in tester.widgetList<RichText>(find.byType(RichText))) {
            texte.text.visitChildren((morceau) {
              expect(morceau.style?.fontSize ?? 14, greaterThanOrEqualTo(13),
                  reason: '$ecran : ${morceau.toPlainText()}');
              return true;
            });
          }
        }

        final backend = FauxBackend([
          inter(1, 'En retard', jours: -2, statut: 'EN_COURS'),
          inter(2, 'Pompe')..['type'] = 'CURATIF',
          inter(3, 'Filtre', statut: 'REALISE'),
        ]);
        backend.stock = [
          {'pieceId': 5, 'pieceNom': 'Joint', 'pieceReference': 'JT-1', 'quantite': 4, 'critique': true},
        ];
        await tester.pumpWidget(GmaoApp(
          services: AppServices(
            stockage: StockageMemoire(),
            store: SessionStoreMemoire(token: jwtValide(), utilisateur: bob()),
            client: backend.client,
            urlServeur: 'http://serveur-test:8080',
          ),
        ));
        await tester.pumpAndSettle();
        await verifier('liste');

        backend.horsReseau = true;
        await tester.tap(find.byTooltip('Actualiser'));
        await tester.pumpAndSettle();
        await verifier('liste hors ligne');
        backend.horsReseau = false;

        await tester.tap(find.text('Pompe'));
        await tester.pumpAndSettle();
        await verifier('fiche et formulaire');
        await tester.tap(find.text("Clôturer l'intervention"));
        await tester.pumpAndSettle();
        expect(find.text('Le compte rendu est obligatoire.'), findsWidgets);
        await verifier('compte rendu manquant');
        await tester.tap(find.text('Ajouter une pièce du véhicule'));
        await tester.pumpAndSettle();
        expect(find.text('4 en stock'), findsOneWidget);
        await verifier('stock du véhicule');
        await tester.tapAt(const Offset(200, 5));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        backend.detail = {
          'compteRendu': 'Fait',
          'checklist': [
            {'libelle': 'EPI', 'fait': false},
          ],
        };
        await tester.tap(find.text('Filtre'));
        await tester.pumpAndSettle();
        await verifier('fiche clôturée');
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Mon profil'));
        await tester.pumpAndSettle();
        await verifier('profil');
        await tester.tap(find.text('Se déconnecter'));
        await tester.pumpAndSettle();
        await verifier('connexion');
        semantique.dispose();
      });
    }
  });

  testWidgets('très gros caractères sur petit écran : profil et connexion', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(320, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GmaoApp(
      services: AppServices(
        stockage: StockageMemoire(),
        store: SessionStoreMemoire(token: jwtValide(), utilisateur: bob()),
        client: FauxBackend([]).client,
        urlServeur: 'http://serveur-test:8080',
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mon profil'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
