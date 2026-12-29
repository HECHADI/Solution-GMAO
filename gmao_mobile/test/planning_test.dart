import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmao_mobile/models/intervention.dart';
import 'package:gmao_mobile/models/planning.dart';
import 'package:gmao_mobile/services/itineraire_service.dart';
import 'package:gmao_mobile/widgets/intervention_card.dart';

Intervention inter(
  int id, {
  DateTime? debut,
  DateTime? fin,
  InterventionStatus statut = InterventionStatus.aFaire,
  String titre = 'Intervention',
  String? equipement,
  String? numeroSerie,
  String? adresse,
  String? gps,
}) =>
    Intervention(
      id: id,
      titre: titre,
      statut: statut,
      type: InterventionType.curatif,
      dateDebut: debut,
      dateFin: fin,
      equipementNom: equipement,
      equipementNumeroSerie: numeroSerie,
      siteNom: 'Entrepôt Lyon Sud',
      siteAdresse: adresse,
      siteGps: gps,
      clientNom: 'Société Bêta',
    );

List<int> ids(List<Intervention> liste) => liste.map((i) => i.id).toList();

void main() {
  final maintenant = DateTime(2026, 12, 22, 10, 30);

  group('Planning.repartir', () {
    test('aujourd\'hui : tous les statuts, triés par heure', () {
      final p = Planning.repartir([
        inter(1, debut: DateTime(2026, 12, 22, 14)),
        inter(2, debut: DateTime(2026, 12, 22, 8), statut: InterventionStatus.realise),
        inter(3, debut: DateTime(2026, 12, 22, 10), statut: InterventionStatus.enCours),
      ], maintenant: maintenant);

      expect(ids(p.aujourdhui), [2, 3, 1]);
      expect(ids(p.terminees), [2]);
      expect(p.enRetard, isEmpty);
      expect(p.aVenir, isEmpty);
    });

    test('limites de la journée : 00:00 inclus, minuit suivant exclu', () {
      final p = Planning.repartir([
        inter(1, debut: DateTime(2026, 12, 22)),
        inter(2, debut: DateTime(2026, 12, 22, 23, 59, 59)),
        inter(3, debut: DateTime(2026, 12, 23)),
        inter(4, debut: DateTime(2026, 12, 21, 23, 59, 59)),
      ], maintenant: maintenant);

      expect(ids(p.aujourdhui), [1, 2]);
      expect(ids(p.aVenir), [3]);
      expect(ids(p.enRetard), [4]);
    });

    test('un jour passé et non réalisée : en retard, jamais perdue', () {
      final p = Planning.repartir([
        inter(1, debut: DateTime(2026, 7, 8, 9), statut: InterventionStatus.enCours),
        inter(2, debut: DateTime(2026, 12, 21, 9)),
        inter(3, debut: DateTime(2026, 12, 21, 9), statut: InterventionStatus.realise),
      ], maintenant: maintenant);

      expect(ids(p.enRetard), [1, 2]);
      expect(ids(p.terminees), [3]);
    });

    test('à venir : par date, sans date à la fin', () {
      final p = Planning.repartir([
        inter(1),
        inter(2, debut: DateTime(2027, 1, 4)),
        inter(3, debut: DateTime(2026, 12, 23)),
      ], maintenant: maintenant);

      expect(ids(p.aVenir), [3, 2, 1]);
    });

    test('terminées : la dernière clôturée en premier, sans date à la fin', () {
      final p = Planning.repartir([
        inter(1, debut: DateTime(2026, 12, 1), statut: InterventionStatus.realise),
        inter(2, debut: DateTime(2026, 12, 20), statut: InterventionStatus.realise),
        inter(3, statut: InterventionStatus.realise),
        // Prévue en juillet, clôturée aujourd'hui.
        inter(
          4,
          debut: DateTime(2026, 7, 8),
          fin: DateTime(2026, 12, 22, 9),
          statut: InterventionStatus.realise,
        ),
      ], maintenant: maintenant);

      expect(ids(p.terminees), [4, 2, 1, 3]);
      expect(p.aVenir, isEmpty);
    });

    test('chaque intervention apparaît dans au moins un onglet', () {
      final toutes = [
        for (final (index, statut) in InterventionStatus.values.indexed)
          for (final (rang, debut) in [
            null,
            DateTime(2026, 12, 1),
            DateTime(2026, 12, 22, 9),
            DateTime(2027),
          ].indexed)
            inter(index * 10 + rang, debut: debut, statut: statut),
      ];
      final p = Planning.repartir(toutes, maintenant: maintenant);
      final affichees = {
        ...ids(p.enRetard),
        ...ids(p.aujourdhui),
        ...ids(p.aVenir),
        ...ids(p.terminees),
      };
      expect(affichees, ids(toutes).toSet());
    });
  });

  group('Recherche', () {
    final i = inter(
      1,
      titre: 'Contrôle pression',
      equipement: 'Compresseur A1',
      numeroSerie: 'SN-2024-001',
      adresse: '45 avenue du Parc, 69002 Lyon',
    );

    test('sans accents ni majuscules, dans tous les champs', () {
      for (final mot in ['controle', 'CONTRÔLE', 'compresseur', 'sn-2024', 'entrepot', '69002', 'beta']) {
        expect(Planning.correspond(i, mot), isTrue, reason: mot);
      }
      expect(Planning.correspond(i, 'pompe'), isFalse);
    });

    test('tous les mots doivent être présents, dans n\'importe quel ordre', () {
      expect(Planning.correspond(i, '  lyon   controle '), isTrue);
      expect(Planning.correspond(i, 'lyon pompe'), isFalse);
      expect(Planning.correspond(i, '   '), isTrue);
    });
  });

  group('Itinéraire', () {
    test('coordonnées GPS, sinon adresse, sinon rien', () {
      expect(ItineraireService.destination(inter(1, gps: '45.7640, 4.8357', adresse: 'Lyon')),
          '45.764,4.8357');
      expect(ItineraireService.destination(inter(1, gps: 'inconnu', adresse: 'Lyon')), 'Lyon');
      expect(ItineraireService.destination(inter(1, gps: '123.0,4.8', adresse: 'Lyon')), 'Lyon');
      expect(ItineraireService.destination(inter(1)), isNull);
    });

    test('un lien adapté à chaque plateforme', () {
      List<String> liens(TargetPlatform plateforme, {bool web = false}) =>
          ItineraireService.liens('45.764,4.8357', plateforme: plateforme, web: web)
              .map((l) => l.toString())
              .toList();
      const google =
          'https://www.google.com/maps/dir/?api=1&destination=45.764%2C4.8357';

      expect(liens(TargetPlatform.android), [google, 'geo:0,0?q=45.764%2C4.8357']);
      expect(liens(TargetPlatform.iOS).first, 'https://maps.apple.com/?daddr=45.764%2C4.8357');
      expect(liens(TargetPlatform.android, web: true), [google]);
    });

    test('essaie le lien suivant si le premier échoue', () async {
      final essais = <Uri>[];
      final service = ItineraireService(ouvrirLien: (lien) async {
        essais.add(lien);
        if (essais.length == 1) throw Exception('aucune application');
        return true;
      });

      expect(await service.ouvrir(inter(1, gps: '45.7640,4.8357')), isTrue);
      expect(essais, hasLength(2));
    });

    test('aucune application : false, sans exception', () async {
      final service = ItineraireService(ouvrirLien: (_) async => false);
      expect(await service.ouvrir(inter(1, gps: '45.7640,4.8357')), isFalse);
    });
  });

  test('date de la carte : heure seule aujourd\'hui, date sinon', () {
    String date(DateTime? d) => InterventionCard.formaterDate(d, maintenant);
    expect(date(DateTime(2026, 12, 22, 8, 5)), '08:05');
    expect(date(DateTime(2026, 12, 23, 9)), 'mer. 23/12 à 09:00');
    expect(date(DateTime(2027, 1, 4, 14, 30)), 'lun. 04/01/2027 à 14:30');
    expect(date(null), 'Date à définir');
  });
}
