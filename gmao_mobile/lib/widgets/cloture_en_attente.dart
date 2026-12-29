import 'package:flutter/material.dart';

import '../models/saisie_cloture.dart';
import '../theme/theme_gmao.dart';
import '../utils/format_date.dart';
import 'section_fiche.dart';

/// Clôture validée par le technicien et pas encore reçue par le serveur, en
/// lecture seule.
class ClotureEnAttente extends StatelessWidget {
  const ClotureEnAttente({
    super.key,
    required this.saisie,
    required this.envoiEnCours,
    required this.onEnvoyer,
  });

  final SaisieCloture saisie;
  final bool envoiEnCours;
  final VoidCallback onEnvoyer;

  @override
  Widget build(BuildContext context) {
    final date = saisie.clotureeLe?.toLocal();
    final raison = saisie.message;
    final faits = saisie.checklist.where((c) => c.fait).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CarteFiche(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (envoiEnCours)
                      const SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(strokeWidth: 3),
                      )
                    else
                      Icon(Icons.cloud_upload, size: 32, color: context.couleurs.enAttente),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          envoiEnCours
                              ? 'Envoi de la clôture…'
                              : "Clôture en attente d'envoi",
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!saisie.surTelephone)
                  Text(
                    "Impossible de l'enregistrer sur ton téléphone (mémoire pleine ?). "
                    "Ne ferme pas l'application avant l'envoi.",
                    style: TextStyle(color: context.couleurs.danger, fontWeight: FontWeight.bold),
                  )
                else if (envoiEnCours)
                  const Text(
                    'Elle est enregistrée sur ton téléphone : tu peux revenir à la '
                    'liste sans attendre.',
                  )
                else ...[
                  if (raison != null) ...[Text(raison), const SizedBox(height: 8)],
                  const Text(
                    'Elle est enregistrée sur ton téléphone et partira toute seule '
                    "quand le serveur répondra, si l'application est ouverte.",
                  ),
                ],
                if (!envoiEnCours) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: onEnvoyer,
                    icon: const Icon(Icons.send),
                    label: const Text('Envoyer maintenant'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const TitreSection('Ce qui sera envoyé'),
        CarteFiche(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                if (date != null)
                  LigneInfo(
                    icone: Icons.schedule,
                    texte: 'Clôturée le ${formaterJourHeure(date)}',
                  ),
                LigneInfo(
                  icone: Icons.description,
                  texte: saisie.compteRendu.trim(),
                ),
                LigneInfo(
                  icone: Icons.checklist,
                  texte: 'Tâches faites : $faits / ${saisie.checklist.length}',
                ),
                LigneInfo(
                  icone: Icons.photo_library,
                  texte: 'Photos : ${saisie.photos.length}',
                ),
                LigneInfo(
                  icone: Icons.build,
                  texte: saisie.pieces.isEmpty
                      ? 'Aucune pièce utilisée'
                      : [for (final p in saisie.pieces) '${p.quantite} × ${p.nom}'].join('\n'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}
