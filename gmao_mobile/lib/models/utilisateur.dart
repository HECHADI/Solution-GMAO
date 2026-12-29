enum RoleUtilisateur { manager, technicien }

class Utilisateur {
  Utilisateur({
    required this.id,
    required this.nom,
    required this.email,
    required this.role,
  });

  final int id;
  final String nom;
  final String email;
  final RoleUtilisateur role;

  bool get estTechnicien => role == RoleUtilisateur.technicien;

  /// Libellé affiché (profil, en-têtes).
  String get libelleRole => estTechnicien ? 'Technicien' : 'Manager';

  factory Utilisateur.fromJson(Map<String, dynamic> json) {
    return Utilisateur(
      id: (json['id'] as num).toInt(),
      nom: json['nom']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      // Tout rôle autre que TECHNICIEN est refusé sur le mobile
      role: json['role']?.toString().toUpperCase() == 'TECHNICIEN'
          ? RoleUtilisateur.technicien
          : RoleUtilisateur.manager,
    );
  }

  /// Format du backend (UtilisateurResponse), pour la mise en cache locale.
  Map<String, dynamic> toJson() => {
        'id': id,
        'nom': nom,
        'email': email,
        'role': estTechnicien ? 'TECHNICIEN' : 'MANAGER',
      };
}
