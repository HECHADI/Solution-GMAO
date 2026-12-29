enum InterventionStatus { aFaire, enCours, realise }

enum InterventionType { preventif, curatif }

/// Intervention telle que renvoyée par le backend (InterventionResponse).
class Intervention {
  Intervention({
    required this.id,
    required this.titre,
    required this.statut,
    required this.type,
    this.description,
    this.dateDebut,
    this.dateFin,
    this.dureeEstimee,
    this.equipementId,
    this.equipementNom,
    this.equipementNumeroSerie,
    String? siteNom,
    this.siteAdresse,
    this.siteGps,
    String? clientNom,
    this.clientTelephone,
    this.technicienId,
  })  : siteNom = _texteOu(siteNom, 'Site non renseigné'),
        clientNom = _texteOu(clientNom, 'Client non renseigné');

  final int id;
  final String titre;
  final String? description;
  final InterventionStatus statut;
  final InterventionType type;

  /// Heure de début planifiée.
  final DateTime? dateDebut;
  final DateTime? dateFin;

  /// Durée estimée en minutes.
  final int? dureeEstimee;

  final int? equipementId;
  final String? equipementNom;
  final String? equipementNumeroSerie;

  final String siteNom;
  final String? siteAdresse;

  /// Coordonnées GPS du site au format "latitude,longitude".
  final String? siteGps;

  final String clientNom;
  final String? clientTelephone;

  final int? technicienId;

  bool get estRealisee => statut == InterventionStatus.realise;

  /// Latitude du site, null si les coordonnées sont absentes ou illisibles.
  double? get latitude => _coordonnee(0);

  /// Longitude du site, null si les coordonnées sont absentes ou illisibles.
  double? get longitude => _coordonnee(1);

  double? _coordonnee(int index) {
    final parties = siteGps?.split(',');
    if (parties == null || parties.length != 2) return null;
    return double.tryParse(parties[index].trim());
  }

  factory Intervention.fromJson(Map<String, dynamic> json) {
    return Intervention(
      id: (json['id'] as num).toInt(),
      titre: _texteOu(json['titre'], 'Intervention #${json['id']}'),
      description: _texteOuNull(json['description']),
      statut: _parseStatut(json['statut']?.toString()),
      type: json['type']?.toString().toUpperCase() == 'PREVENTIF'
          ? InterventionType.preventif
          : InterventionType.curatif,
      dateDebut: _date(json['dateDebut']),
      dateFin: _date(json['dateFin']),
      dureeEstimee: (json['dureeEstimee'] as num?)?.toInt(),
      equipementId: (json['equipementId'] as num?)?.toInt(),
      equipementNom: _texteOuNull(json['equipementNom']),
      equipementNumeroSerie: _texteOuNull(json['equipementNumeroSerie']),
      siteNom: _texteOuNull(json['siteNom']),
      siteAdresse: _texteOuNull(json['siteAdresse']),
      siteGps: _texteOuNull(json['siteGps']),
      clientNom: _texteOuNull(json['clientNom']),
      clientTelephone: _texteOuNull(json['clientTelephone']),
      technicienId: (json['technicienId'] as num?)?.toInt(),
    );
  }

  /// Statuts du backend : exactement A_FAIRE, EN_COURS, REALISE.
  static InterventionStatus _parseStatut(String? statut) {
    switch (statut) {
      case 'EN_COURS':
        return InterventionStatus.enCours;
      case 'REALISE':
        return InterventionStatus.realise;
      case 'A_FAIRE':
      default:
        return InterventionStatus.aFaire;
    }
  }

  /// Le backend envoie des LocalDateTime sans fuseau ("2026-12-20T14:00:00") :
  /// interprétés comme heure locale, ce qui correspond au planning.
  static DateTime? _date(dynamic valeur) =>
      valeur == null ? null : DateTime.tryParse(valeur.toString());

  static String? _texteOuNull(dynamic valeur) {
    final texte = valeur?.toString().trim();
    return texte == null || texte.isEmpty ? null : texte;
  }

  static String _texteOu(dynamic valeur, String parDefaut) =>
      _texteOuNull(valeur) ?? parDefaut;
}
