import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gmao_mobile/models/cloture_data.dart';
import 'package:gmao_mobile/models/intervention.dart';
import 'package:gmao_mobile/models/intervention_detail.dart';

import 'support.dart';

InterventionDetail _detail([Map<String, dynamic> champs = const {}]) => InterventionDetail.fromJson({
      'intervention': inter(7, 'Pompe', statut: 'REALISE'),
      'compteRendu': 'Fait',
      'checklist': [
        {'libelle': 'EPI', 'fait': true},
      ],
      'signaturePresente': true,
      'nombrePhotos': 1,
      'piecesUtilisees': [
        {'pieceId': 5, 'reference': 'JT-1', 'nom': 'Joint', 'quantite': 2},
      ],
      'historique': <Object>[],
      ...champs,
    });

ClotureData _envoi({
  String compteRendu = ' Fait ',
  bool epi = true,
  int photos = 1,
  int quantite = 2,
}) =>
    ClotureData(
      compteRendu: compteRendu,
      signaturePng: Uint8List(1),
      checklist: [ChecklistItem('EPI', fait: epi)],
      photos: List.generate(photos, (_) => PhotoCloture(octets: Uint8List(1), nom: 'p.jpg')),
      pieces: [
        PieceConsommee(
          pieceId: 5,
          nom: 'Joint',
          reference: 'JT-1',
          stockDisponible: 9,
          quantite: quantite,
        ),
      ],
    );

void main() {
  test('champs absents ou nuls : valeurs vides', () {
    final d = InterventionDetail.fromJson({
      'intervention': inter(7, 'Pompe'),
      'compteRendu': null,
      'historique': [
        {'id': 1, 'titre': 'Ancienne', 'type': 'CURATIF', 'date': null},
      ],
    });
    expect(d.compteRendu, isNull);
    expect(d.pieces, isEmpty);
    expect(d.historique.single.type, InterventionType.curatif);
    expect(d.historique.single.date, isNull);
  });

  test('correspondA : même contenu', () => expect(_detail().correspondA(_envoi()), isTrue));

  test('correspondA : la moindre différence compte', () {
    expect(_detail().correspondA(_envoi(compteRendu: 'Autre')), isFalse);
    expect(_detail().correspondA(_envoi(epi: false)), isFalse);
    expect(_detail().correspondA(_envoi(photos: 2)), isFalse);
    expect(_detail().correspondA(_envoi(quantite: 1)), isFalse);
    expect(_detail({'piecesUtilisees': <Object>[]}).correspondA(_envoi()), isFalse);
    expect(
      _detail({'intervention': inter(7, 'Pompe', statut: 'EN_COURS')}).correspondA(_envoi()),
      isFalse,
    );
  });
}
