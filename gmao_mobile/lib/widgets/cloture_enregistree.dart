import 'package:flutter/material.dart';

import '../models/intervention_detail.dart';
import '../theme/theme_gmao.dart';
import '../utils/format_date.dart';
import 'section_fiche.dart';

/// Ce qui a été enregistré à la clôture, en lecture seule.
class ClotureEnregistree extends StatelessWidget {
  const ClotureEnregistree({
    super.key,
    required this.dateFin,
    required this.detail,
    required this.erreur,
    required this.onReessayer,
  });

  final DateTime? dateFin;

  /// null tant que la fiche complète n'est pas chargée.
  final InterventionDetail? detail;
  final String? erreur;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    final fin = dateFin;
    final d = detail;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CarteFiche(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Icon(Icons.verified, color: context.couleurs.realise, size: 36),
            title: const Text(
              'Intervention clôturée',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: fin == null ? null : Text('Le ${formaterJourHeure(fin)}'),
          ),
        ),
        const SizedBox(height: 20),
        if (d == null)
          CarteFiche(child: EtatSection(erreur: erreur, onReessayer: onReessayer))
        else
          ..._contenu(context, d),
        const SizedBox(height: 32),
      ],
    );
  }

  List<Widget> _contenu(BuildContext context, InterventionDetail d) {
    return [
      const TitreSection('Compte rendu'),
      CarteFiche(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          child: Text(
            d.compteRendu ?? 'Pas de compte rendu enregistré.',
            style: const TextStyle(fontSize: 15),
          ),
        ),
      ),
      const SizedBox(height: 20),
      if (d.checklist.isNotEmpty) ...[
        const TitreSection('Tâches'),
        CarteFiche(
          child: Column(
            children: [
              for (final point in d.checklist)
                ListTile(
                  leading: point.fait
                      ? Icon(
                          Icons.check_circle,
                          color: context.couleurs.realise,
                          semanticLabel: 'Fait',
                        )
                      : Icon(
                          Icons.cancel_outlined,
                          color: context.couleurs.enCours,
                          semanticLabel: 'Non fait',
                        ),
                  title: Text(point.libelle),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
      const TitreSection('Pièces utilisées'),
      CarteFiche(
        child: Column(
          children: [
            if (d.pieces.isEmpty) const ListTile(title: Text('Aucune pièce utilisée.')),
            for (final piece in d.pieces)
              ListTile(
                title: Text(piece.nom),
                subtitle: piece.reference.isEmpty ? null : Text(piece.reference),
                trailing: Text(
                  '× ${piece.quantite}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      const TitreSection('Photos et signature'),
      CarteFiche(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            children: [
              LigneInfo(
                icone: Icons.photo_library,
                texte: switch (d.nombrePhotos) {
                  0 => 'Aucune photo',
                  1 => '1 photo enregistrée',
                  final n => '$n photos enregistrées',
                },
              ),
              LigneInfo(
                icone: Icons.draw,
                texte: d.signaturePresente
                    ? 'Signature du client enregistrée'
                    : 'Pas de signature enregistrée',
              ),
            ],
          ),
        ),
      ),
    ];
  }
}
