import 'package:flutter/material.dart';

import '../theme/theme_gmao.dart';

/// Carte utilisée par toutes les sections de la fiche (style : ThemeGmao).
class CarteFiche extends StatelessWidget {
  const CarteFiche({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(child: child);
  }
}

class TitreSection extends StatelessWidget {
  const TitreSection(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          texte,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: context.schema.primary,
          ),
        ),
      ),
    );
  }
}

/// Icône + texte, avec une précision facultative en dessous.
class LigneInfo extends StatelessWidget {
  const LigneInfo({
    super.key,
    required this.icone,
    required this.texte,
    this.detail,
  });

  final IconData icone;
  final String texte;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 20, color: context.schema.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texte, style: const TextStyle(fontSize: 16)),
                if (detail != null)
                  Text(detail!, style: TextStyle(fontSize: 14, color: context.schema.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Chargement ou erreur d'une partie de la fiche (le reste reste utilisable).
class EtatSection extends StatelessWidget {
  const EtatSection({super.key, required this.erreur, required this.onReessayer});

  /// null = chargement en cours.
  final String? erreur;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    final message = erreur;
    if (message == null) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3, semanticsLabel: 'Chargement'),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          TextButton.icon(
            onPressed: onReessayer,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ],
      ),
    );
  }
}
