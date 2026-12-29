import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gmao_mobile/models/cloture_data.dart';
import 'package:gmao_mobile/models/intervention.dart';
import 'package:gmao_mobile/models/ligne_stock.dart';
import 'package:gmao_mobile/models/utilisateur.dart';
import 'package:gmao_mobile/services/jwt.dart';

import 'support.dart';

void main() {
  group('Intervention.fromJson (InterventionResponse du backend)', () {
    test('lit tous les champs utiles', () {
      final i = Intervention.fromJson({
        'id': 12,
        'titre': 'Remplacement filtre',
        'description': 'Filtre colmaté',
        'type': 'PREVENTIF',
        'statut': 'EN_COURS',
        'dateDebut': '2026-12-20T14:00:00',
        'dateFin': '2026-12-20T15:00:00',
        'dureeEstimee': 60,
        'equipementId': 3,
        'equipementNom': 'Compresseur',
        'equipementNumeroSerie': 'SN-2024-001',
        'siteNom': 'Usine Nord',
        'siteAdresse': '12 rue de l\'Industrie, Lille',
        'siteGps': '50.6292, 3.0573',
        'clientNom': 'Acme',
        'clientTelephone': '03 20 00 00 00',
        'technicienId': 2,
      });

      expect(i.id, 12);
      expect(i.statut, InterventionStatus.enCours);
      expect(i.type, InterventionType.preventif);
      expect(i.dateDebut, DateTime(2026, 12, 20, 14));
      expect(i.siteAdresse, contains('Lille'));
      expect(i.clientTelephone, '03 20 00 00 00');
      expect(i.latitude, closeTo(50.6292, 1e-6));
      expect(i.longitude, closeTo(3.0573, 1e-6));
      expect(i.estRealisee, isFalse);
    });

    test('champs absents : valeurs lisibles, pas d\'exception', () {
      final i = Intervention.fromJson({'id': 1, 'statut': 'REALISE', 'type': 'CURATIF'});
      expect(i.titre, 'Intervention #1');
      expect(i.siteNom, 'Site non renseigné');
      expect(i.clientNom, 'Client non renseigné');
      expect(i.latitude, isNull);
      expect(i.estRealisee, isTrue);
    });
  });

  test('ClotureData.toJson : format exact de ClotureRequest', () {
    final signature = Uint8List.fromList([137, 80, 78, 71]);
    final photo = Uint8List.fromList([255, 216, 255, 224]);
    final json = ClotureData(
      compteRendu: '  Filtre remplacé  ',
      signaturePng: signature,
      checklist: [ChecklistItem('Mise en sécurité', fait: true), ChecklistItem('Nettoyage')],
      photos: [PhotoCloture(octets: photo, nom: 'p1.jpg')],
      pieces: [
        PieceConsommee(pieceId: 4, nom: 'Filtre', reference: 'FIL-001', stockDisponible: 5, quantite: 2),
        PieceConsommee(pieceId: 7, nom: 'Joint', reference: 'JNT', stockDisponible: 3, quantite: 0),
      ],
    ).toJson();

    expect(json.keys, unorderedEquals(['compteRendu', 'signatureBase64', 'checklist', 'photos', 'pieces']));
    expect(json['compteRendu'], 'Filtre remplacé');
    expect(base64Decode(json['signatureBase64'] as String), signature);
    expect(json['checklist'], [
      {'libelle': 'Mise en sécurité', 'fait': true},
      {'libelle': 'Nettoyage', 'fait': false},
    ]);
    expect(json['photos'], [base64Encode(photo)]);
    // Une quantité à 0 n'est pas envoyée
    expect(json['pieces'], [
      {'pieceId': 4, 'quantite': 2},
    ]);
    // Encodable tel quel par jsonEncode (ce que fait ApiClient)
    expect(() => jsonEncode(json), returnsNormally);
  });

  test('LigneStock.fromJson (StockVehiculeResponse)', () {
    final l = LigneStock.fromJson({
      'id': 9,
      'pieceId': 4,
      'pieceReference': 'FIL-001',
      'pieceNom': 'Filtre à air',
      'quantite': 5,
      'critique': false,
    });
    expect(l.pieceId, 4);
    expect(l.reference, 'FIL-001');
    expect(l.nom, 'Filtre à air');
    expect(l.quantite, 5);
    expect(l.critique, isFalse);
  });

  group('Utilisateur', () {
    test('seul TECHNICIEN est accepté comme technicien', () {
      expect(Utilisateur.fromJson(jsonUtilisateur(role: 'TECHNICIEN')).estTechnicien, isTrue);
      expect(Utilisateur.fromJson(jsonUtilisateur(role: 'MANAGER')).estTechnicien, isFalse);
    });

    test('aller-retour JSON pour le cache', () {
      final u = bob();
      final relu = Utilisateur.fromJson(u.toJson());
      expect(relu.id, u.id);
      expect(relu.email, u.email);
      expect(relu.estTechnicien, isTrue);
    });
  });

  group('Jwt', () {
    test('lit la date d\'expiration', () {
      final exp = DateTime.utc(2030, 1, 1, 12);
      expect(Jwt.expiration(jwtExpirantLe(exp)), exp);
    });

    test('expiré / valide / illisible', () {
      expect(Jwt.estExpire(jwtValide()), isFalse);
      expect(Jwt.estExpire(jwtExpire()), isTrue);
      expect(Jwt.estExpire('pas-un-jwt'), isTrue);
    });
  });
}
