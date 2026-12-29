import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'services/services.dart';
import 'services/session_manager.dart';
import 'theme/theme_gmao.dart';

void main() {
  runApp(GmaoApp());
}

class GmaoApp extends StatefulWidget {
  /// [services] permet aux tests d'injecter de faux services.
  const GmaoApp({super.key, this.services});

  final AppServices? services;

  @override
  State<GmaoApp> createState() => _GmaoAppState();
}

class _GmaoAppState extends State<GmaoApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final AppServices _services;
  late final AppLifecycleListener _cycleDeVie;
  EtatSession? _dernierEtat;

  @override
  void initState() {
    super.initState();
    _services = widget.services ?? AppServices();
    _services.session.addListener(_surChangementSession);
    _cycleDeVie = AppLifecycleListener(
      onResume: _services.reprendre,
      onHide: _services.suspendre,
    );
    _services.preferences.charger();
    _services.session.restaurer();
  }

  @override
  void dispose() {
    _cycleDeVie.dispose();
    _services.suspendre();
    _services.session.removeListener(_surChangementSession);
    super.dispose();
  }

  /// Session terminée (déconnexion, token expiré, 401) alors qu'un écran est
  /// ouvert par-dessus la liste : on referme tout pour revenir à l'AuthGate,
  /// qui affiche alors l'écran de connexion avec le message.
  void _surChangementSession() {
    final etat = _services.session.etat;
    if (etat == EtatSession.deconnecte && _dernierEtat == EtatSession.connecte) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
    _dernierEtat = etat;
  }

  @override
  Widget build(BuildContext context) {
    return ServicesScope(
      services: _services,
      child: ListenableBuilder(
        listenable: _services.preferences,
        builder: (context, _) => MaterialApp(
          title: 'GMAO Technicien',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navigatorKey,
          theme: ThemeGmao.clair,
          darkTheme: ThemeGmao.sombre,
          themeMode: _services.preferences.theme,
          // Textes intégrés de Flutter (retour, copier, coller…) en français.
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Icônes de la barre d'état lisibles sur les écrans sans AppBar.
          builder: (context, enfant) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: enfant!,
          ),
          home: const AuthGate(),
        ),
      ),
    );
  }
}

/// Affiche l'écran qui correspond à l'état de la session : chargement au
/// démarrage, connexion, ou liste des interventions.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final session = ServicesScope.of(context).session;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        switch (session.etat) {
          case EtatSession.verification:
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(semanticsLabel: 'Ouverture de la session'),
              ),
            );
          case EtatSession.deconnecte:
            return LoginScreen(message: session.message);
          case EtatSession.connecte:
            return const DashboardScreen();
        }
      },
    );
  }
}
