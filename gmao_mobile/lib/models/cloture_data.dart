import 'dart:convert';
import 'dart:typed_data';

/// Un point de la checklist de clôture.
class ChecklistItem {
  ChecklistItem(this.libelle, {this.fait = false});

  final String libelle;
  bool fait;

  Map<String, dynamic> toJson() => {'libelle': libelle, 'fait': fait};
}

/// Photo prise ou choisie, déjà compressée par image_picker (~1280 px).
/// On garde les octets (et non un chemin de fichier) : sur le web,
/// XFile.path n'est qu'une URL blob temporaire.
class PhotoCloture {
  PhotoCloture({required this.octets, required this.nom});

  final Uint8List octets;
  final String nom;
}

/// Pièce du stock véhicule consommée pendant l'intervention.
class PieceConsommee {
  PieceConsommee({
    required this.pieceId,
    required this.nom,
    required this.reference,
    required this.stockDisponible,
    this.quantite = 1,
  });

  final int pieceId;
  final String nom;
  final String reference;

  /// Quantité dans le véhicule au moment du choix : maximum sélectionnable.
  final int stockDisponible;
  int quantite;

  Map<String, dynamic> toJson() => {'pieceId': pieceId, 'quantite': quantite};
}

/// Données envoyées à POST /api/interventions/{id}/cloturer.
///
/// Format exact attendu par le backend (ClotureRequest.java) :
/// ```json
/// {
///   "compteRendu": "...",                      // obligatoire
///   "signatureBase64": "PNG en base64",        // obligatoire
///   "checklist": [{"libelle": "...", "fait": true}],
///   "photos": ["JPEG en base64", "..."],       // 5 maximum
///   "pieces": [{"pieceId": 1, "quantite": 2}],
///   "dateCloture": "2026-12-22T09:15:00.000Z"  // seulement si envoi différé
/// }
/// ```
class ClotureData {
  ClotureData({
    required this.compteRendu,
    required this.signaturePng,
    this.checklist = const [],
    this.photos = const [],
    this.pieces = const [],
    this.dateCloture,
  });

  /// Limite contrôlée aussi par le backend.
  static const int photosMax = 5;

  final String compteRendu;
  final Uint8List signaturePng;
  final List<ChecklistItem> checklist;
  final List<PhotoCloture> photos;
  final List<PieceConsommee> pieces;

  /// Heure réelle (UTC) d'une clôture faite sans réseau et envoyée plus tard ;
  /// null = le serveur prend l'heure de réception.
  final DateTime? dateCloture;

  Map<String, dynamic> toJson() => {
        'compteRendu': compteRendu.trim(),
        'signatureBase64': base64Encode(signaturePng),
        'checklist': checklist.map((c) => c.toJson()).toList(),
        'photos': photos.map((p) => base64Encode(p.octets)).toList(),
        'pieces': pieces.where((p) => p.quantite > 0).map((p) => p.toJson()).toList(),
        if (dateCloture != null) 'dateCloture': dateCloture!.toUtc().toIso8601String(),
      };
}
