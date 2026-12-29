import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/utilisateur.dart';

/// Stockage sécurisé de la session : token JWT et utilisateur connecté.
///
/// flutter_secure_storage gère le web (WebCrypto), Android (Keystore) et iOS
/// (Keychain) : pas de dart:html ni de code propre à une plateforme.
///
/// L'utilisateur est gardé en cache pour pouvoir rouvrir l'application sans
/// réseau (le token est alors vérifié localement par sa date d'expiration).
class SessionStore {
  SessionStore({FlutterSecureStorage? stockage})
      : _stockage = stockage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _stockage;

  /// Même clé que les versions précédentes : les sessions déjà ouvertes
  /// sur les téléphones restent valides après la mise à jour.
  static const String _cleToken = 'jwt_token';
  static const String _cleUtilisateur = 'utilisateur_courant';

  Future<String?> lireToken() => _stockage.read(key: _cleToken);

  Future<Utilisateur?> lireUtilisateur() async {
    final brut = await _stockage.read(key: _cleUtilisateur);
    if (brut == null) return null;
    try {
      return Utilisateur.fromJson(jsonDecode(brut) as Map<String, dynamic>);
    } catch (_) {
      return null; // cache illisible : on l'ignore
    }
  }

  Future<void> enregistrer(String token, Utilisateur utilisateur) async {
    await _stockage.write(key: _cleToken, value: token);
    await enregistrerUtilisateur(utilisateur);
  }

  Future<void> enregistrerUtilisateur(Utilisateur utilisateur) =>
      _stockage.write(key: _cleUtilisateur, value: jsonEncode(utilisateur.toJson()));

  Future<void> effacer() async {
    await _stockage.delete(key: _cleToken);
    await _stockage.delete(key: _cleUtilisateur);
  }
}
