import 'package:flutter/material.dart';

import '../models/intervention.dart';
import '../models/saisie_cloture.dart';
import '../theme/theme_gmao.dart';

/// Étiquette colorée (statut, type), commune à la liste et à la fiche.
class Pastille extends StatelessWidget {
  const Pastille({super.key, required this.texte, required this.couleur, this.icone});

  /// À faire en bleu, en cours en orange, réalisé en vert, comme sur le web.
  factory Pastille.statut(InterventionStatus statut) {
    switch (statut) {
      case InterventionStatus.aFaire:
        return Pastille(texte: 'À FAIRE', couleur: (c) => c.aFaire);
      case InterventionStatus.enCours:
        return Pastille(texte: 'EN COURS', couleur: (c) => c.enCours);
      case InterventionStatus.realise:
        return Pastille(texte: 'RÉALISÉ', couleur: (c) => c.realise);
    }
  }

  factory Pastille.type(InterventionType type) {
    switch (type) {
      case InterventionType.preventif:
        return Pastille(
          texte: 'Préventif',
          couleur: (c) => c.preventif,
          icone: Icons.event_repeat,
        );
      case InterventionType.curatif:
        return Pastille(texte: 'Curatif', couleur: (c) => c.curatif, icone: Icons.build);
    }
  }

  /// Clôture faite sur ce téléphone et pas (encore) acceptée par le serveur ;
  /// null pour un simple brouillon.
  static Pastille? saisie(EtatSaisie etat) {
    switch (etat) {
      case EtatSaisie.brouillon:
        return null;
      case EtatSaisie.enAttente:
        return Pastille(
          texte: 'Clôture à envoyer',
          couleur: (c) => c.enAttente,
          icone: Icons.cloud_upload,
        );
      case EtatSaisie.refusee:
        return Pastille(
          texte: 'Clôture refusée',
          couleur: (c) => c.danger,
          icone: Icons.error,
        );
    }
  }

  final String texte;

  /// Couleur dans le thème courant (clair ou sombre).
  final Color Function(CouleursGmao couleurs) couleur;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final couleur = this.couleur(context.couleurs);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: CouleursGmao.teinte(couleur),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: couleur.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null) ...[
            Icon(icone, size: 14, color: couleur),
            const SizedBox(width: 4),
          ],
          Text(
            texte,
            style: TextStyle(color: couleur, fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
