import 'package:flutter/material.dart';

import '../models/saisie_cloture.dart';
import '../theme/theme_gmao.dart';
import 'section_fiche.dart';

/// Clôture refusée par le serveur : la raison, puis soit l'invitation à
/// corriger le formulaire affiché dessous, soit ce qui avait été écrit et un
/// bouton pour l'abandonner.
class SaisieRefusee extends StatelessWidget {
  const SaisieRefusee({
    super.key,
    required this.saisie,
    required this.corrigible,
    required this.onSupprimer,
  });

  final SaisieCloture saisie;

  /// Vrai si le formulaire est affiché dessous.
  final bool corrigible;
  final VoidCallback onSupprimer;

  Future<void> _confirmerSuppression(BuildContext context) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ta saisie ?'),
        content: const Text(
          'Le compte rendu, les photos et la signature gardés sur ce téléphone '
          'seront effacés définitivement.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: CouleursGmao.boutonDanger,
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirme == true) onSupprimer();
  }

  @override
  Widget build(BuildContext context) {
    return CarteFiche(
      child: Container(
        width: double.infinity,
        color: CouleursGmao.teinte(context.couleurs.danger),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error, color: context.couleurs.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Clôture refusée',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: context.couleurs.danger,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(saisie.message ?? 'Le serveur a refusé cette clôture.'),
            const SizedBox(height: 8),
            if (corrigible)
              const Text('Ta saisie est ci-dessous : corrige-la, puis clôture à nouveau.')
            else ...[
              const Text('Ton compte rendu, non enregistré par le serveur :'),
              const SizedBox(height: 4),
              SelectableText(
                saisie.compteRendu.trim().isEmpty ? '(vide)' : saisie.compteRendu.trim(),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => _confirmerSuppression(context),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Supprimer ma saisie'),
                style: TextButton.styleFrom(foregroundColor: context.couleurs.danger),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
