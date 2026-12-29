import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_service.dart';
import 'cache_local.dart';
import 'envoi_clotures.dart';
import 'intervention_service.dart';
import 'itineraire_service.dart';
import 'preferences.dart';
import 'saisies_cloture.dart';
import 'session_manager.dart';
import 'session_store.dart';
import 'stock_service.dart';
import 'stockage_local.dart';

/// Assemble les services de l'application (un seul ApiClient, un seul
/// SessionManager). Les paramètres permettent aux tests d'injecter un faux
/// stockage, un faux client HTTP et une fausse ouverture de lien.
class AppServices {
  factory AppServices({
    SessionStore? store,
    StockageLocal? stockage,
    http.Client? client,
    String? urlServeur,
    OuvreurLien? ouvrirLien,
  }) {
    final sessionStore = store ?? SessionStore();
    final api =
        ApiClient(lireToken: sessionStore.lireToken, client: client, urlServeur: urlServeur);
    final auth = AuthService(api, sessionStore);
    final session = SessionManager(auth, sessionStore);
    // Token expiré ou 401 → retour à l'écran de connexion avec le message
    api.surSessionExpiree = session.expirer;
    final local = stockage ?? StockageHive();
    final cache = CacheLocal(local);
    final interventions = InterventionService(api, cache);
    final saisies = SaisiesCloture(local);
    return AppServices._(
      api: api,
      auth: auth,
      session: session,
      interventions: interventions,
      stock: StockService(api, cache),
      itineraires: ItineraireService(ouvrirLien: ouvrirLien),
      saisies: saisies,
      envois: EnvoiClotures(interventions, saisies),
      cache: cache,
      preferences: Preferences(local),
    );
  }

  AppServices._({
    required this.api,
    required this.auth,
    required this.session,
    required this.interventions,
    required this.stock,
    required this.itineraires,
    required this.saisies,
    required this.envois,
    required this._cache,
    required this.preferences,
  }) {
    session.addListener(_surChangementSession);
  }

  final ApiClient api;
  final AuthService auth;
  final SessionManager session;
  final InterventionService interventions;
  final StockService stock;
  final ItineraireService itineraires;

  /// Clôtures en cours de saisie ou en attente d'envoi, sur le téléphone.
  final SaisiesCloture saisies;
  final EnvoiClotures envois;
  final CacheLocal _cache;

  /// Réglages de l'application sur ce téléphone (thème).
  final Preferences preferences;

  EtatSession? _dernierEtat;

  /// Connexion : relit les clôtures de ce technicien et envoie celles qui
  /// attendent. Déconnexion : elles restent sur le téléphone, mais la copie
  /// du planning est effacée.
  Future<void> _surChangementSession() async {
    if (session.etat == _dernierEtat) return;
    _dernierEtat = session.etat;
    switch (session.etat) {
      case EtatSession.verification:
        break;
      case EtatSession.connecte:
        await saisies.charger(session.utilisateur!.id);
        reprendre();
      case EtatSession.deconnecte:
        envois.suspendre();
        saisies.decharger();
        await _cache.vider();
    }
  }

  /// Application de nouveau à l'écran.
  void reprendre() {
    if (session.etat == EtatSession.connecte) envois.activer();
  }

  /// Application en arrière-plan ou fermée : le système peut l'arrêter sans
  /// prévenir, les brouillons sont écrits tout de suite.
  void suspendre() {
    envois.suspendre();
    saisies.toutEcrire();
  }
}

/// Rend [AppServices] accessible à tous les écrans :
/// `ServicesScope.of(context).interventions`.
class ServicesScope extends InheritedWidget {
  const ServicesScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ServicesScope>();
    assert(scope != null, 'ServicesScope absent au-dessus de ce widget');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(ServicesScope oldWidget) => services != oldWidget.services;
}
