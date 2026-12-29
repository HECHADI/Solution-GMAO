import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:signature/signature.dart' show Point, PointType;

import 'cloture_data.dart';

enum EtatSaisie {
  /// En cours de rédaction.
  brouillon,

  /// Validée par le technicien, pas encore reçue par le serveur.
  enAttente,

  /// Refusée par le serveur : à corriger.
  refusee,
}

/// Photo d'une saisie. [octets] est null tant qu'elle n'a pas été relue du
/// stockage local.
class PhotoSaisie {
  PhotoSaisie({required this.cle, required this.nom, this.octets});

  /// Clé dans le stockage local.
  final String cle;
  final String nom;
  Uint8List? octets;
}

/// Clôture d'une intervention, de la première lettre saisie jusqu'à sa
/// réception par le serveur. Conservée sur le téléphone par SaisiesCloture.
///
/// Brouillon, attente et refus sont trois états du MÊME enregistrement :
/// passer de l'un à l'autre est une seule écriture, rien ne peut être perdu ni
/// dupliqué si l'application est fermée à ce moment-là.
class SaisieCloture {
  SaisieCloture({
    required this.technicienId,
    required this.interventionId,
    required this.titre,
  });

  final int technicienId;
  final int interventionId;

  /// Titre de l'intervention, pour les messages.
  final String titre;

  EtatSaisie etat = EtatSaisie.brouillon;

  /// Raison du refus, ou du dernier envoi manqué.
  String? message;

  /// Heure (UTC) à laquelle le technicien a validé la clôture.
  DateTime? clotureeLe;

  String compteRendu = '';
  List<ChecklistItem> checklist = [
    ChecklistItem('Mise en sécurité (EPI, Consignation)'),
    ChecklistItem("Diagnostic visuel de l'équipement"),
    ChecklistItem('Intervention technique selon consigne'),
    ChecklistItem('Nettoyage de la zone de travail'),
  ];
  final List<PhotoSaisie> photos = [];
  final List<PieceConsommee> pieces = [];

  /// Tracé de la signature, et son image une fois la clôture validée.
  List<Point> signature = [];
  Uint8List? signaturePng;

  // État interne de SaisiesCloture, non enregistré.
  final Set<String> photosEcrites = {};
  bool supprimee = false;

  /// Faux si la dernière écriture sur le téléphone a échoué.
  bool surTelephone = true;

  static String prefixeCles(int technicienId) => 'saisie/$technicienId/';
  static String prefixePhotos(int technicienId) => 'photo/$technicienId/';

  String get cle => '${prefixeCles(technicienId)}$interventionId';

  PhotoSaisie nouvellePhoto(Uint8List octets, String nom) => PhotoSaisie(
        cle: '${prefixePhotos(technicienId)}$interventionId/'
            '${DateTime.now().microsecondsSinceEpoch}',
        nom: nom,
        octets: octets,
      );

  bool get estVide =>
      compteRendu.trim().isEmpty &&
      photos.isEmpty &&
      pieces.isEmpty &&
      signature.isEmpty &&
      checklist.every((c) => !c.fait);

  /// Au-delà, l'heure de clôture est transmise au serveur ; en dessous, c'est
  /// un envoi direct et l'heure du serveur fait foi.
  static const Duration _delaiEnvoiDirect = Duration(minutes: 2);

  /// Données à envoyer. Les photos doivent avoir été relues.
  ClotureData versCloture(DateTime maintenant) {
    final validee = clotureeLe;
    final differee = validee != null && maintenant.difference(validee) > _delaiEnvoiDirect;
    return ClotureData(
      compteRendu: compteRendu,
      signaturePng: signaturePng ?? Uint8List(0),
      checklist: List.of(checklist),
      photos: [
        for (final p in photos)
          if (p.octets case final octets?) PhotoCloture(octets: octets, nom: p.nom),
      ],
      pieces: List.of(pieces),
      dateCloture: differee ? validee : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'interventionId': interventionId,
        'titre': titre,
        'etat': etat.name,
        'message': message,
        'clotureeLe': clotureeLe?.toIso8601String(),
        'compteRendu': compteRendu,
        'checklist': [for (final c in checklist) c.toJson()],
        'photos': [
          for (final p in photos) {'cle': p.cle, 'nom': p.nom},
        ],
        'pieces': [
          for (final p in pieces)
            {
              'pieceId': p.pieceId,
              'nom': p.nom,
              'reference': p.reference,
              'stockDisponible': p.stockDisponible,
              'quantite': p.quantite,
            },
        ],
        'signature': [
          for (final p in signature) [p.offset.dx, p.offset.dy, p.type.index, p.pressure],
        ],
        'signaturePng': signaturePng == null ? null : base64Encode(signaturePng!),
      };

  factory SaisieCloture.fromJson(int technicienId, Map<String, dynamic> json) {
    final date = json['clotureeLe'] as String?;
    final png = json['signaturePng'] as String?;
    final saisie = SaisieCloture(
      technicienId: technicienId,
      interventionId: json['interventionId'] as int,
      titre: json['titre'] as String,
    )
      ..etat = EtatSaisie.values.byName(json['etat'] as String)
      ..message = json['message'] as String?
      ..clotureeLe = date == null ? null : DateTime.parse(date)
      ..compteRendu = json['compteRendu'] as String
      ..checklist = [
        for (final c in json['checklist'] as List)
          ChecklistItem(c['libelle'] as String, fait: c['fait'] as bool),
      ]
      ..signature = [
        for (final p in json['signature'] as List)
          Point(
            Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
            PointType.values[p[2] as int],
            (p[3] as num).toDouble(),
          ),
      ]
      ..signaturePng = png == null ? null : base64Decode(png);
    for (final p in json['photos'] as List) {
      final photo = PhotoSaisie(cle: p['cle'] as String, nom: p['nom'] as String);
      saisie.photos.add(photo);
      saisie.photosEcrites.add(photo.cle);
    }
    for (final p in json['pieces'] as List) {
      saisie.pieces.add(PieceConsommee(
        pieceId: p['pieceId'] as int,
        nom: p['nom'] as String,
        reference: p['reference'] as String,
        stockDisponible: p['stockDisponible'] as int,
        quantite: p['quantite'] as int,
      ));
    }
    return saisie;
  }
}
