import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmao_mobile/main.dart';
import 'package:gmao_mobile/models/intervention.dart';
import 'package:gmao_mobile/models/saisie_cloture.dart';
import 'package:gmao_mobile/services/envoi_clotures.dart';
import 'package:gmao_mobile/services/services.dart';
import 'package:gmao_mobile/services/stockage_local.dart';
import 'package:hive_ce/hive_ce.dart';

import 'support.dart';

final Uint8List _png = Uint8List.fromList([1, 2, 3]);

void main() {
  late StockageMemoire telephone;
  late FauxBackend backend;
  setUp(() {
    telephone = StockageMemoire();
    backend = FauxBackend([inter(7, 'Pompe', statut: 'EN_COURS'), inter(8, 'Filtre')]);
  });

  /// Application ouverte sur ce téléphone, bob connecté.
  AppServices application() => AppServices(
        stockage: telephone,
        store: SessionStoreMemoire(token: jwtValide(), utilisateur: bob()),
        client: backend.client,
        urlServeur: 'http://serveur-test:8080',
      );

  Future<SaisieCloture> saisir(AppServices s, int id, {String texte = 'Fait'}) async {
    final saisie = await s.saisies.ouvrir(
      Intervention.fromJson(backend.interventions.firstWhere((i) => i['id'] == id)),
    );
    return saisie..compteRendu = texte;
  }

  /// Laisse finir les opérations en cours (stockage, réseau simulé).
  Future<void> attendre() => Future<void>.delayed(const Duration(milliseconds: 20));

  group('envoi différé', () {
    test('sans réseau : gardée, puis envoyée après réouverture avec photos et heure réelle',
        () async {
      final s1 = application();
      await s1.session.restaurer();
      await attendre();
      backend.horsReseau = true;
      final saisie = await saisir(s1, 7);
      saisie.photos.add(saisie.nouvellePhoto(Uint8List.fromList([9, 9]), 'a.jpg'));
      expect(await s1.envois.validerEtEnvoyer(saisie, _png), ResultatEnvoi.enAttente);
      s1.suspendre(); // application fermée

      // Validée il y a 3 heures.
      final il3h = DateTime.now().toUtc().subtract(const Duration(hours: 3));
      final json = jsonDecode(telephone.valeurs['saisie/2/7']! as String) as Map<String, dynamic>;
      telephone.valeurs['saisie/2/7'] = jsonEncode({...json, 'clotureeLe': il3h.toIso8601String()});

      backend.horsReseau = false;
      final s2 = application();
      await s2.session.restaurer();
      await attendre();
      s2.suspendre();

      final corps = backend.clotures.single;
      expect(corps['compteRendu'], 'Fait');
      expect(corps['signatureBase64'], base64Encode(_png));
      expect(corps['photos'], [base64Encode([9, 9])]);
      expect(DateTime.parse(corps['dateCloture'] as String), il3h);
      expect(s2.saisies.enAttente, isEmpty);
      expect(telephone.valeurs.keys.where((c) => !c.startsWith('cache/')), isEmpty);
    });

    test('envoi direct : pas de dateCloture, le serveur prend son heure', () async {
      final s = application();
      await s.session.restaurer();
      await s.envois.validerEtEnvoyer(await saisir(s, 7), _png);
      s.suspendre();
      expect(backend.clotures.single.containsKey('dateCloture'), isFalse);
    });

    test('plusieurs en attente : dans l\'ordre, et une refusée ne bloque pas la suite', () async {
      final s = application();
      await s.session.restaurer();
      await attendre();
      backend.horsReseau = true;
      await s.envois.validerEtEnvoyer(await saisir(s, 8, texte: 'refusez-moi'), _png);
      await s.envois.validerEtEnvoyer(await saisir(s, 7), _png);

      backend
        ..horsReseau = false
        ..cloturer = (id, corps) async => corps['compteRendu'] == 'refusez-moi'
            ? FauxBackend.reponse({'message': 'Pièce introuvable.'}, 404)
            : backend.enregistrerCloture(id, corps);
      backend.clotures.clear();
      await s.envois.envoyerTout();
      s.suspendre();

      expect(backend.clotures.map((c) => c['compteRendu']), ['refusez-moi', 'Fait']);
      expect(s.saisies.enAttente, isEmpty);
      expect(s.saisies.refusees.single.message, 'Pièce introuvable.');
    });

    test('erreur 500 : temporaire, la clôture reste en attente', () async {
      backend.cloturer = (id, corps) async => FauxBackend.reponse({'message': 'Panne.'}, 500);
      final s = application();
      await s.session.restaurer();
      final resultat = await s.envois.validerEtEnvoyer(await saisir(s, 7), _png);
      s.suspendre();
      expect(resultat, ResultatEnvoi.enAttente);
      expect(s.saisies.enAttente.single.message, 'Panne.');
    });

    test('deux demandes simultanées : un seul envoi', () async {
      final s = application();
      await s.session.restaurer();
      await attendre();
      final saisie = await saisir(s, 7);
      await Future.wait([
        s.envois.validerEtEnvoyer(saisie, _png),
        s.envois.envoyerTout(),
        s.envois.envoyer(saisie),
      ]);
      await s.envois.envoyerTout();
      s.suspendre();
      expect(backend.clotures, hasLength(1));
    });

    test('téléphone plein : signalé, et envoyée quand même si le réseau répond', () async {
      final s = application();
      await s.session.restaurer();
      await attendre();
      telephone.plein = true;
      backend.horsReseau = true;
      final saisie = await saisir(s, 7);
      expect(await s.envois.validerEtEnvoyer(saisie, _png), ResultatEnvoi.enAttente);
      expect(saisie.surTelephone, isFalse);
      backend.horsReseau = false;
      await s.envois.envoyerTout();
      s.suspendre();
      expect(backend.clotures, hasLength(1));
    });

    test('un autre technicien ne voit ni n\'envoie la clôture', () async {
      final s = application();
      await s.session.restaurer();
      await attendre();
      backend.horsReseau = true;
      await s.envois.validerEtEnvoyer(await saisir(s, 7), _png);
      await s.session.deconnecter();
      await attendre();
      expect(telephone.valeurs.keys.where((c) => c.startsWith('cache/')), isEmpty);

      backend.horsReseau = false;
      await s.saisies.charger(3);
      s.envois.activer();
      await attendre();
      expect(s.saisies.enAttente, isEmpty);
      expect(backend.clotures, isEmpty);

      await s.saisies.charger(2);
      expect(s.saisies.enAttente, hasLength(1));
      s.suspendre();
    });
  });

  test('photo supprimée ou orpheline : effacée du téléphone', () async {
    final s = application();
    await s.session.restaurer();
    await attendre();
    final saisie = await saisir(s, 7);
    saisie.photos.add(saisie.nouvellePhoto(_png, 'a.jpg'));
    await s.saisies.enregistrer(saisie);
    expect(telephone.valeurs.keys.where((c) => c.startsWith('photo/')), hasLength(1));
    saisie.photos.clear();
    await s.saisies.enregistrer(saisie);
    expect(telephone.valeurs.keys.where((c) => c.startsWith('photo/')), isEmpty);

    telephone.valeurs['photo/2/99/1'] = _png;
    telephone.valeurs['photo/3/99/1'] = _png; // d'un autre technicien
    await s.saisies.charger(2);
    s.suspendre();
    expect(telephone.valeurs.keys.where((c) => c.startsWith('photo/')), ['photo/3/99/1']);
  });

  testWidgets('sans réseau au démarrage : dernière liste reçue, avec sa date', (tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GmaoApp(services: application()));
    await tester.pumpAndSettle();
    expect(find.text('Pompe'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    backend.horsReseau = true;
    await tester.pumpWidget(GmaoApp(key: UniqueKey(), services: application()));
    await tester.pumpAndSettle();
    expect(find.text('Pompe'), findsOneWidget);
    expect(find.textContaining('Liste du '), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('envoi automatique au retour du réseau, sans rien toucher', (tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = application();
    await tester.pumpWidget(GmaoApp(services: s));
    await tester.pumpAndSettle();
    backend.horsReseau = true;
    await s.envois.validerEtEnvoyer(await saisir(s, 7), _png);
    await tester.pumpAndSettle();
    expect(find.text("1 clôture en attente d'envoi"), findsOneWidget);

    // Déconnexion : le technicien est prévenu.
    await tester.tap(find.byTooltip('Mon profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();
    expect(find.text('Une clôture n’est pas envoyée'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    backend.horsReseau = false;
    await tester.pump(EnvoiClotures.intervalle);
    await tester.pumpAndSettle();
    expect(find.text('Intervention clôturée avec succès : Pompe'), findsOneWidget);
    expect(find.text('Terminées (1)'), findsOneWidget);
  });

  testWidgets('clôture refusée et intervention réassignée : le texte reste lisible',
      (tester) async {
    final s = application();
    await tester.pumpWidget(GmaoApp(services: s));
    await tester.pumpAndSettle();
    backend.cloturer = (id, corps) async => FauxBackend.reponse(
        {'message': "Cette intervention n'est pas assignée à votre compte."}, 403);
    await s.envois.validerEtEnvoyer(await saisir(s, 7, texte: 'Mon travail'), _png);
    backend.interventions = [backend.interventions.last];
    await tester.tap(find.byTooltip('Actualiser'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Voir'));
    await tester.pumpAndSettle();
    expect(find.textContaining("pas assignée à votre compte"), findsOneWidget);
    expect(find.text('Mon travail'), findsOneWidget);
  });

  testWidgets('pièces hors ligne : dernier stock connu, moins ce qui attend', (tester) async {
    backend.stock = [
      {'pieceId': 5, 'pieceNom': 'Joint', 'pieceReference': 'JT-1', 'quantite': 4},
    ];
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = application();
    await tester.pumpWidget(GmaoApp(services: s));
    await tester.pumpAndSettle();
    backend.horsReseau = true;
    final autre = await saisir(s, 8);
    await tester.tap(find.text('Pompe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter une pièce du véhicule'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4 en stock'));
    await tester.pumpAndSettle();
    final saisie = await saisir(s, 7);
    autre.pieces.addAll(saisie.pieces);
    await s.envois.validerEtEnvoyer(autre, _png);
    saisie.pieces.clear();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pompe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter une pièce du véhicule'));
    await tester.pumpAndSettle();
    expect(find.text('3 en stock'), findsOneWidget);
  });

  test('StockageHive : textes et photos relus après fermeture', () async {
    final dossier = await Directory.systemTemp.createTemp('gmao_hive_test');
    addTearDown(() async {
      await Hive.close();
      await dossier.delete(recursive: true);
    });
    final photo = Uint8List.fromList(List.generate(200000, (i) => i % 256));
    final avant = StockageHive(dossier: dossier.path);
    await avant.ecrire({'photo/2/7/1': photo, 'saisie/2/7': '{"é":1}', 'cache/x': 'y'});
    await avant.supprimer(['cache/x']);
    await Hive.close();

    final apres = StockageHive(dossier: dossier.path);
    expect(await apres.cles('saisie/2/'), ['saisie/2/7']);
    expect(await apres.lire('saisie/2/7'), '{"é":1}');
    expect(await apres.lire('photo/2/7/1'), isA<Uint8List>());
    expect(await apres.lire('photo/2/7/1'), photo);
    expect(await apres.lire('cache/x'), isNull);
  });
}
