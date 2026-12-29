import 'package:flutter/foundation.dart';

import '../models/utilisateur.dart';
import 'api_exception.dart';
import 'auth_service.dart';
import 'jwt.dart';
import 'session_store.dart';

enum EtatSession { verification, connecte, deconnecte }

/// État de la session, écouté par l'AuthGate (main.dart) qui affiche
/// l'écran de connexion ou l'application.
///
/// Toute sortie de session passe par ici : déconnexion volontaire, token
/// expiré (vérifié localement ou 401 du serveur), compte manager refusé.
/// [message] est alors affiché sur l'écran de connexion.
class SessionManager extends ChangeNotifier {
  SessionManager(this._auth, this._store);

  final AuthService _auth;
  final SessionStore _store;

  EtatSession _etat = EtatSession.verification;
  Utilisateur? _utilisateur;
  String? _message;
  bool _horsLigne = false;

  EtatSession get etat => _etat;
  Utilisateur? get utilisateur => _utilisateur;

  /// Message à afficher sur l'écran de connexion (session expirée…), ou null.
  String? get message => _message;

  /// Vrai si la session a été rouverte sans pouvoir joindre le serveur.
  bool get horsLigne => _horsLigne;

  /// Au démarrage : rouvre la session enregistrée si elle est encore valide.
  Future<void> restaurer() async {
    try {
      final token = await _store.lireToken();
      if (token == null) {
        _passerDeconnecte(null);
        return;
      }
      if (Jwt.estExpire(token)) {
        await _store.effacer();
        _passerDeconnecte(messageSessionExpiree);
        return;
      }

      try {
        final utilisateur = await _auth.utilisateurCourant();
        if (!utilisateur.estTechnicien) {
          await _store.effacer();
          _passerDeconnecte(messageReserveTechniciens);
          return;
        }
        _passerConnecte(utilisateur, horsLigne: false);
      } on SessionExpireeException catch (e) {
        await _store.effacer();
        _passerDeconnecte(e.message);
      } on ApiException catch (e) {
        // Pas de réseau ou serveur en panne : le token est encore valide
        // (vérifié ci-dessus), on rouvre la session avec l'utilisateur en cache.
        final enCache = await _store.lireUtilisateur();
        if (enCache != null && enCache.estTechnicien) {
          _passerConnecte(enCache, horsLigne: e is ReseauException);
        } else {
          _passerDeconnecte(e.message);
        }
      }
    } catch (_) {
      // Stockage sécurisé indisponible : on repart d'une session vide.
      _passerDeconnecte(null);
    }
  }

  /// Connexion depuis l'écran de login. Lève [ApiException] (message affichable).
  Future<void> connecter(String email, String motDePasse) async {
    final utilisateur = await _auth.connecter(email, motDePasse);
    _passerConnecte(utilisateur, horsLigne: false);
  }

  /// Déconnexion volontaire (ou forcée, avec un message pour l'écran de login).
  Future<void> deconnecter({String? message}) async {
    try {
      await _auth.deconnecter();
    } catch (_) {
      // Même si l'effacement échoue, l'utilisateur doit revenir au login.
    } finally {
      _passerDeconnecte(message);
    }
  }

  /// Appelée par ApiClient quand le token est expiré ou refusé (401).
  void expirer(String message) {
    if (_etat != EtatSession.connecte) return;
    deconnecter(message: message);
  }

  void _passerConnecte(Utilisateur utilisateur, {required bool horsLigne}) {
    _utilisateur = utilisateur;
    _horsLigne = horsLigne;
    _message = null;
    _etat = EtatSession.connecte;
    notifyListeners();
  }

  void _passerDeconnecte(String? message) {
    _utilisateur = null;
    _horsLigne = false;
    _message = message;
    _etat = EtatSession.deconnecte;
    notifyListeners();
  }
}
