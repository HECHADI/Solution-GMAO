import 'package:flutter/material.dart';

import '../models/intervention_detail.dart';
import '../theme/theme_gmao.dart';
import '../utils/format_date.dart';
import 'pastille.dart';
import 'section_fiche.dart';

/// Dernières interventions réalisées sur l'équipement, repliées par défaut
/// pour laisser la place au formulaire.
class HistoriqueEquipement extends StatelessWidget {
  const HistoriqueEquipement({
    super.key,
    required this.lignes,
    required this.erreur,
    required this.onReessayer,
  });

  /// null tant que la fiche complète n'est pas chargée.
  final List<LigneHistorique>? lignes;
  final String? erreur;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    final historique = lignes;
    return CarteFiche(
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(Icons.history, color: context.schema.primary),
        title: Text(
          historique == null
              ? "Historique de l'équipement"
              : "Historique de l'équipement (${historique.length})",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        children: [
          if (historique == null)
            EtatSection(erreur: erreur, onReessayer: onReessayer)
          else if (historique.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Text('Aucune intervention réalisée sur cet équipement.'),
            )
          else
            for (final ligne in historique) _LigneHistorique(ligne),
        ],
      ),
    );
  }
}

class _LigneHistorique extends StatelessWidget {
  const _LigneHistorique(this.ligne);

  final LigneHistorique ligne;

  @override
  Widget build(BuildContext context) {
    final date = ligne.date;
    final technicien = ligne.technicienNom;
    final infos = [
      if (date != null) formaterJour(date),
      ?technicien,
    ].join(' · ');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: context.schema.outlineVariant))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ligne.titre, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Pastille.type(ligne.type),
              if (infos.isNotEmpty)
                Text(infos, style: TextStyle(fontSize: 14, color: context.schema.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 6),
          Text(ligne.compteRendu ?? 'Pas de compte rendu enregistré.'),
        ],
      ),
    );
  }
}
