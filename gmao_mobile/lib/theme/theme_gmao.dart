import 'package:flutter/material.dart';

/// Couleurs de l'application web (gmao-frontend/src/theme-variables.css).
///
/// Mêmes teintes que le web. Pour rester lisible dehors, tout texte coloré a un
/// contraste d'au moins 4,5 sur son fond (vérifié par test/theme_test.dart) :
/// les couleurs de statut du web, trop pâles sur blanc, sont donc foncées dans
/// le thème clair et trois sont éclaircies dans le thème sombre.
class _Web {
  static const accent = Color(0xFF6366F1); // --accent
  static const accentClair = Color(0xFF818CF8); // --accent-light

  // Thème sombre
  static const fondSombre = Color(0xFF0A0F1E); // --bg-base
  static const surfaceSombre = Color(0xFF111827); // --bg-surface
  static const releveSombre = Color(0xFF1E293B); // --bg-elevated
  static const texteSombre = Color(0xFFF1F5F9); // --text-primary
  static const texte2Sombre = Color(0xFF94A3B8); // --text-secondary

  // Thème clair
  static const fondClair = Color(0xFFF1F5F9);
  static const surfaceClaire = Color(0xFFFFFFFF);
  static const releveClair = Color(0xFFF8FAFC);
  static const texteClair = Color(0xFF0F172A);
  static const texte2Clair = Color(0xFF475569);
}

/// Accent foncé : le texte blanc y a un contraste de 6,3 (4,47 sur #6366F1).
const Color _accentBouton = Color(0xFF4F46E5);

/// Couleurs qui ont un sens dans la GMAO, différentes en clair et en sombre.
/// Accès : `context.couleurs.enCours`.
@immutable
class CouleursGmao extends ThemeExtension<CouleursGmao> {
  const CouleursGmao({
    required this.aFaire,
    required this.enCours,
    required this.realise,
    required this.preventif,
    required this.curatif,
    required this.enAttente,
    required this.danger,
  });

  // Texte, icônes et pastilles
  final Color aFaire;
  final Color enCours;
  final Color realise;
  final Color preventif;
  final Color curatif;

  /// Clôture gardée sur le téléphone, pas encore envoyée.
  final Color enAttente;
  final Color danger;

  // Fonds de boutons et de messages, sous un texte blanc, dans les deux thèmes
  static const Color boutonDemarrer = Color(0xFFC2410C);
  static const Color boutonValider = Color(0xFF047857);
  static const Color boutonDanger = Color(0xFFB91C1C);

  static const clair = CouleursGmao(
    aFaire: Color(0xFF1D4ED8),
    enCours: Color(0xFFB93A08),
    realise: Color(0xFF046C4E),
    preventif: Color(0xFF155E75),
    curatif: Color(0xFFB91C1C),
    enAttente: Color(0xFF6D28D9),
    danger: Color(0xFFB91C1C),
  );

  static const sombre = CouleursGmao(
    aFaire: Color(0xFF60A5FA),
    enCours: Color(0xFFF59E0B), // --color-en-cours
    realise: Color(0xFF10B981), // --color-realise
    preventif: Color(0xFF06B6D4), // --color-preventif
    curatif: Color(0xFFF87171),
    enAttente: Color(0xFFA78BFA),
    danger: Color(0xFFF87171),
  );

  /// Fond léger d'une pastille ou d'un bandeau de cette couleur.
  static Color teinte(Color couleur) => couleur.withValues(alpha: 0.12);

  @override
  CouleursGmao copyWith({
    Color? aFaire,
    Color? enCours,
    Color? realise,
    Color? preventif,
    Color? curatif,
    Color? enAttente,
    Color? danger,
  }) =>
      CouleursGmao(
        aFaire: aFaire ?? this.aFaire,
        enCours: enCours ?? this.enCours,
        realise: realise ?? this.realise,
        preventif: preventif ?? this.preventif,
        curatif: curatif ?? this.curatif,
        enAttente: enAttente ?? this.enAttente,
        danger: danger ?? this.danger,
      );

  @override
  CouleursGmao lerp(CouleursGmao? autre, double t) {
    if (autre == null) return this;
    return CouleursGmao(
      aFaire: Color.lerp(aFaire, autre.aFaire, t)!,
      enCours: Color.lerp(enCours, autre.enCours, t)!,
      realise: Color.lerp(realise, autre.realise, t)!,
      preventif: Color.lerp(preventif, autre.preventif, t)!,
      curatif: Color.lerp(curatif, autre.curatif, t)!,
      enAttente: Color.lerp(enAttente, autre.enAttente, t)!,
      danger: Color.lerp(danger, autre.danger, t)!,
    );
  }
}

extension ThemeDuContexte on BuildContext {
  ColorScheme get schema => Theme.of(this).colorScheme;
  CouleursGmao get couleurs => Theme.of(this).extension<CouleursGmao>()!;
}

/// Thèmes clair et sombre de l'application.
class ThemeGmao {
  ThemeGmao._();

  static final ThemeData clair = _construire(
    schema: ColorScheme.fromSeed(seedColor: _Web.accent).copyWith(
      primary: _accentBouton,
      onPrimary: Colors.white,
      surface: _Web.surfaceClaire,
      onSurface: _Web.texteClair,
      onSurfaceVariant: _Web.texte2Clair,
      surfaceContainerLowest: _Web.surfaceClaire,
      surfaceContainerLow: _Web.surfaceClaire,
      surfaceContainer: _Web.releveClair,
      surfaceContainerHigh: _Web.surfaceClaire,
      surfaceContainerHighest: const Color(0xFFE2E8F0),
      outline: const Color(0xFF64748B),
      outlineVariant: const Color(0xFFCBD5E1),
      error: CouleursGmao.clair.danger,
    ),
    couleurs: CouleursGmao.clair,
    fond: _Web.fondClair,
    fondBarre: _accentBouton,
    texteBarre: Colors.white,
    ongletActif: Colors.white,
  );

  static final ThemeData sombre = _construire(
    schema: ColorScheme.fromSeed(
      seedColor: _Web.accent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: _Web.accentClair,
      onPrimary: _Web.fondSombre,
      surface: _Web.surfaceSombre,
      onSurface: _Web.texteSombre,
      onSurfaceVariant: _Web.texte2Sombre,
      surfaceContainerLowest: _Web.fondSombre,
      surfaceContainerLow: _Web.surfaceSombre,
      surfaceContainer: _Web.surfaceSombre,
      surfaceContainerHigh: _Web.releveSombre,
      surfaceContainerHighest: const Color(0xFF334155),
      outline: const Color(0xFF64748B),
      outlineVariant: const Color(0xFF334155),
      error: CouleursGmao.sombre.danger,
    ),
    couleurs: CouleursGmao.sombre,
    fond: _Web.fondSombre,
    fondBarre: _Web.surfaceSombre,
    texteBarre: _Web.texteSombre,
    ongletActif: _Web.accentClair,
  );

  static ThemeData _construire({
    required ColorScheme schema,
    required CouleursGmao couleurs,
    required Color fond,
    required Color fondBarre,
    required Color texteBarre,
    required Color ongletActif,
  }) {
    // Boutons hauts et larges : utilisables avec des gants.
    const tailleBouton = Size(64, 52);
    const texteBouton = TextStyle(fontSize: 16, fontWeight: FontWeight.bold);
    final arrondi = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    final bordureChamp = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: schema.outline),
    );

    return ThemeData(
      colorScheme: schema,
      extensions: [couleurs],
      scaffoldBackgroundColor: fond,
      // Mêmes dimensions sur Chrome que sur un téléphone.
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: fondBarre,
        foregroundColor: texteBarre,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: texteBarre,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: ongletActif,
        unselectedLabelColor: texteBarre.withValues(alpha: 0.85),
        indicatorColor: ongletActif,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: schema.surface,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: schema.outlineVariant),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: tailleBouton,
          backgroundColor: _accentBouton,
          foregroundColor: Colors.white,
          textStyle: texteBouton,
          shape: arrondi,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: tailleBouton,
          backgroundColor: _accentBouton,
          foregroundColor: Colors.white,
          textStyle: texteBouton,
          shape: arrondi,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: tailleBouton,
          backgroundColor: schema.surface,
          foregroundColor: schema.primary,
          side: BorderSide(color: schema.primary),
          textStyle: texteBouton,
          shape: arrondi,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: schema.primary,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: schema.surface,
        hintStyle: TextStyle(color: schema.onSurfaceVariant),
        errorStyle: TextStyle(fontSize: 14, color: couleurs.danger),
        errorMaxLines: 3,
        border: bordureChamp,
        enabledBorder: bordureChamp,
        focusedBorder: bordureChamp.copyWith(
          borderSide: const BorderSide(color: _Web.accent, width: 2),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (etats) => etats.contains(WidgetState.selected) ? CouleursGmao.boutonValider : null,
        ),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: BorderSide(color: schema.onSurfaceVariant, width: 2),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: schema.primary),
      dividerTheme: DividerThemeData(color: schema.outlineVariant),
      snackBarTheme: const SnackBarThemeData(
        contentTextStyle: TextStyle(fontSize: 15, color: Colors.white),
        actionTextColor: Colors.white,
      ),
    );
  }
}
