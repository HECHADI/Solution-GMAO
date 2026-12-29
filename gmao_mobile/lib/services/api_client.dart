import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'api_exception.dart';
import 'jwt.dart';

/// Fonction qui fournit le token JWT courant (null si non connecté).
typedef LecteurToken = Future<String?> Function();

/// Point de passage UNIQUE de tous les appels au backend.
///
/// - construit l'URL avec [ApiConfig.uri] (préfixe /api garanti) ;
/// - ajoute le token JWT ;
/// - applique un délai maximum (pas de chargement infini en zone blanche) ;
/// - décode les réponses en UTF-8 (accents) ;
/// - transforme chaque erreur en [ApiException] dont le message vient du
///   champ {"message": "..."} du backend ;
/// - sur token expiré (vérifié localement) ou réponse 401 : appelle
///   [surSessionExpiree] (retour à l'écran de connexion) et lève
///   [SessionExpireeException].
///
/// N'importe pas dart:io : compile sur le web, Android et iOS.
class ApiClient {
  ApiClient({
    required this.lireToken,
    http.Client? client,
    this.surSessionExpiree,
    this.urlServeur,
  }) : _client = client ?? http.Client();

  /// Fournit le token JWT courant (SessionStore.lireToken).
  final LecteurToken lireToken;

  /// Adresse du serveur ; null = ApiConfig.urlServeur (utilisé par les tests).
  final String? urlServeur;

  final http.Client _client;

  /// Appelée (une fois par requête refusée) quand la session a expiré.
  void Function(String message)? surSessionExpiree;

  Future<dynamic> get(String chemin, {bool authentifie = true}) =>
      _envoyer('GET', chemin, authentifie: authentifie);

  Future<dynamic> post(
    String chemin, {
    Object? corps,
    bool authentifie = true,
    Duration? delai,
  }) =>
      _envoyer('POST', chemin, corps: corps, authentifie: authentifie, delai: delai);

  Future<dynamic> _envoyer(
    String methode,
    String chemin, {
    Object? corps,
    required bool authentifie,
    Duration? delai,
  }) async {
    final requete = http.Request(methode, ApiConfig.uri(chemin, serveur: urlServeur));
    requete.headers['Accept'] = 'application/json';

    if (authentifie) {
      final token = await lireToken();
      if (token == null || token.isEmpty || Jwt.estExpire(token)) {
        _sessionExpiree(messageSessionExpiree);
      }
      requete.headers['Authorization'] = 'Bearer $token';
    }
    if (corps != null) {
      requete.headers['Content-Type'] = 'application/json; charset=utf-8';
      requete.body = jsonEncode(corps);
    }

    final http.Response reponse;
    try {
      final flux = await _client.send(requete).timeout(delai ?? ApiConfig.delaiRequete);
      reponse = await http.Response.fromStream(flux).timeout(delai ?? ApiConfig.delaiRequete);
    } on TimeoutException {
      throw const ReseauException(messageDelaiDepasse);
    } on http.ClientException {
      // Pas de réseau, serveur arrêté, mauvaise adresse, CORS refusé (web)…
      throw const ReseauException();
    }

    return _traiter(reponse, authentifie: authentifie);
  }

  dynamic _traiter(http.Response reponse, {required bool authentifie}) {
    // Toujours décoder les octets en UTF-8 : sans « charset » dans la réponse,
    // response.body utiliserait latin-1 et abîmerait les accents.
    final texte = utf8.decode(reponse.bodyBytes, allowMalformed: true);
    final donnees = _jsonOuNull(texte);
    final statut = reponse.statusCode;

    if (statut >= 200 && statut < 300) return donnees;

    final message = _messageBackend(donnees) ?? _messageParDefaut(statut);
    if (statut == 401 && authentifie) {
      _sessionExpiree(message);
    }
    throw ApiException(message, statutHttp: statut);
  }

  Never _sessionExpiree(String message) {
    surSessionExpiree?.call(message);
    throw SessionExpireeException(message);
  }

  static dynamic _jsonOuNull(String texte) {
    if (texte.trim().isEmpty) return null;
    try {
      return jsonDecode(texte);
    } on FormatException {
      return null; // page HTML d'un proxy, texte brut…
    }
  }

  /// Champ {"message": "..."} renvoyé par le GlobalExceptionHandler du backend.
  static String? _messageBackend(dynamic donnees) {
    if (donnees is Map<String, dynamic>) {
      final message = donnees['message'];
      if (message is String && message.trim().isNotEmpty) return message.trim();
    }
    return null;
  }

  /// Utilisé seulement si le backend n'a pas fourni de message.
  static String _messageParDefaut(int statut) {
    if (statut == 401) return messageSessionExpiree;
    if (statut == 403) return 'Accès refusé pour ce compte.';
    if (statut == 404) return 'Ressource introuvable sur le serveur.';
    if (statut >= 500) {
      return 'Le serveur a rencontré un problème. Réessaie dans quelques instants.';
    }
    return 'La demande a été refusée par le serveur.';
  }
}
