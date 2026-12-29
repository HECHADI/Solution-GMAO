/// Une pièce présente dans le véhicule du technicien
/// (StockVehiculeResponse du backend).
class LigneStock {
  LigneStock({
    required this.pieceId,
    required this.reference,
    required this.nom,
    required this.quantite,
    required this.critique,
  });

  final int pieceId;
  final String reference;
  final String nom;
  final int quantite;

  /// Calculé par le backend : quantité inférieure ou égale au seuil d'alerte.
  final bool critique;

  /// Même pièce, avec [quantiteUtilisee] unités de moins.
  LigneStock moins(int quantiteUtilisee) => LigneStock(
        pieceId: pieceId,
        reference: reference,
        nom: nom,
        quantite: quantite - quantiteUtilisee,
        critique: critique,
      );

  factory LigneStock.fromJson(Map<String, dynamic> json) {
    return LigneStock(
      pieceId: (json['pieceId'] as num).toInt(),
      reference: json['pieceReference']?.toString() ?? '',
      nom: json['pieceNom']?.toString() ?? 'Pièce #${json['pieceId']}',
      quantite: (json['quantite'] as num?)?.toInt() ?? 0,
      critique: json['critique'] == true,
    );
  }
}
