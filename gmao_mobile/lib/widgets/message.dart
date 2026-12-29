import 'package:flutter/material.dart';

import '../theme/theme_gmao.dart';

/// Message en bas de l'écran : vert (succès), rouge (erreur) ou orange (à savoir).
void afficherMessage(
  BuildContext context,
  String texte, {
  bool erreur = false,
  bool attention = false,
  SnackBarAction? action,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(texte),
        backgroundColor: erreur
            ? CouleursGmao.boutonDanger
            : attention
                ? CouleursGmao.boutonDemarrer
                : CouleursGmao.boutonValider,
        action: action,
        // Avec une action, Flutter laisse sinon le message affiché sans limite.
        persist: false,
      ),
    );
}
