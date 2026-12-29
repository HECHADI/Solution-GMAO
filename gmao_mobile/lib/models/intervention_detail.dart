import 'cloture_data.dart';
import 'intervention.dart';

/// Fiche complète renvoyée par GET /api/interventions/{id}/detail
/// (InterventionDetailResponse) : l'intervention, ce qui a été enregistré à la
/// clôture et l'historique de l'équipement.
class InterventionDetail {
  InterventionDetail({
    required this.intervention,
    this.compteRendu,
    this.checklist = const [],
    this.signaturePresente = false,
    this.nombrePhotos = 0,
    this.pieces = const [],
    this.historique = const [],
  });

  final Intervention intervention;
  final String? compteRendu;
  final List<ChecklistItem> checklist;
  final bool signaturePresente;
  final int nombrePhotos;
  final List<PieceUtilisee> pieces;

  /// Interventions réalisées sur le même équipement, la plus récente en premier.
  final List<LigneHistorique> historique;

  factory InterventionDetail.fromJson(Map<String, dynamic> json) {
    return InterventionDetail(
      intervention: Intervention.fromJson(json['intervention'] as Map<String, dynamic>),
      compteRendu: _texte(json['compteRendu']),
      checklist: [
        for (final c in _objets(json['checklist']))
          ChecklistItem(c['libelle']?.toString() ?? '', fait: c['fait'] == true),
      ],
      signaturePresente: json['signaturePresente'] == true,
      nombrePhotos: (json['nombrePhotos'] as num?)?.toInt() ?? 0,
      pieces: _objets(json['piecesUtilisees']).map(PieceUtilisee.fromJson).toList(),
      historique: _objets(json['historique']).map(LigneHistorique.fromJson).toList(),
    );
  }

  /// Vrai si ce qui est enregistré est exactement [envoi].
  ///
  /// Sert après une coupure réseau : si la réponse à la clôture s'est perdue
  /// mais que le serveur a bien enregistré CET envoi, c'est un succès. Si le
  /// contenu diffère (saisie modifiée entre deux essais, clôture faite depuis
  /// un autre téléphone), il faut montrer ce qui est réellement enregistré.
  bool correspondA(ClotureData envoi) {
    if (!intervention.estRealisee) return false;
    if ((compteRendu ?? '').trim() != envoi.compteRendu.trim()) return false;
    if (nombrePhotos != envoi.photos.length) return false;

    if (checklist.length != envoi.checklist.length) return false;
    for (var i = 0; i < checklist.length; i++) {
      if (checklist[i].libelle != envoi.checklist[i].libelle ||
          checklist[i].fait != envoi.checklist[i].fait) {
        return false;
      }
    }

    final enregistrees = {for (final p in pieces) p.pieceId: p.quantite};
    final envoyees = {
      for (final p in envoi.pieces)
        if (p.quantite > 0) p.pieceId: p.quantite,
    };
    return enregistrees.length == envoyees.length &&
        envoyees.entries.every((e) => enregistrees[e.key] == e.value);
  }

  static Iterable<Map<String, dynamic>> _objets(dynamic valeur) =>
      valeur is List ? valeur.whereType<Map<String, dynamic>>() : const [];

  static String? _texte(dynamic valeur) {
    final texte = valeur?.toString().trim();
    return texte == null || texte.isEmpty ? null : texte;
  }
}

/// Pièce enregistrée à la clôture.
class PieceUtilisee {
  PieceUtilisee({
    required this.pieceId,
    required this.nom,
    required this.reference,
    required this.quantite,
  });

  final int pieceId;
  final String nom;
  final String reference;
  final int quantite;

  factory PieceUtilisee.fromJson(Map<String, dynamic> json) => PieceUtilisee(
        pieceId: (json['pieceId'] as num).toInt(),
        nom: json['nom']?.toString() ?? 'Pièce sans nom',
        reference: json['reference']?.toString() ?? '',
        quantite: (json['quantite'] as num?)?.toInt() ?? 0,
      );
}

/// Intervention passée sur le même équipement.
class LigneHistorique {
  LigneHistorique({
    required this.id,
    required this.titre,
    required this.type,
    this.date,
    this.technicienNom,
    this.compteRendu,
  });

  final int id;
  final String titre;
  final InterventionType type;
  final DateTime? date;
  final String? technicienNom;
  final String? compteRendu;

  factory LigneHistorique.fromJson(Map<String, dynamic> json) => LigneHistorique(
        id: (json['id'] as num).toInt(),
        titre: InterventionDetail._texte(json['titre']) ?? 'Intervention #${json['id']}',
        type: json['type'] == 'PREVENTIF'
            ? InterventionType.preventif
            : InterventionType.curatif,
        date: json['date'] == null ? null : DateTime.tryParse(json['date'].toString()),
        technicienNom: InterventionDetail._texte(json['technicienNom']),
        compteRendu: InterventionDetail._texte(json['compteRendu']),
      );
}
