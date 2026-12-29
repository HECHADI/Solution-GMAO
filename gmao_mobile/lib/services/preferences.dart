import 'package:flutter/material.dart';

import 'stockage_local.dart';

/// Réglages de l'application sur ce téléphone, gardés après la déconnexion.
class Preferences extends ChangeNotifier {
  Preferences(this._stockage);

  static const String _cleTheme = 'preference/theme';

  final StockageLocal _stockage;

  ThemeMode _theme = ThemeMode.system;

  /// Clair, sombre, ou celui du téléphone (par défaut).
  ThemeMode get theme => _theme;

  Future<void> charger() async {
    try {
      final nom = await _stockage.lire(_cleTheme);
      final theme = ThemeMode.values.asNameMap()[nom];
      if (theme == null || theme == _theme) return;
      _theme = theme;
      notifyListeners();
    } catch (_) {
      // Stockage indisponible : thème du téléphone.
    }
  }

  Future<void> choisirTheme(ThemeMode theme) async {
    if (theme == _theme) return;
    _theme = theme;
    notifyListeners();
    try {
      await _stockage.ecrire({_cleTheme: theme.name});
    } catch (_) {
      // Le choix vaut au moins jusqu'à la fermeture.
    }
  }
}
