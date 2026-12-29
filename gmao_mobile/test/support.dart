import 'dart:convert';

import 'package:gmao_mobile/models/utilisateur.dart';
import 'package:gmao_mobile/services/session_store.dart';
import 'package:gmao_mobile/services/stockage_local.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Stockage de session en mémoire (le vrai utilise flutter_secure_storage,
/// indisponible dans les tests).
class SessionStoreMemoire extends SessionStore {
  SessionStoreMemoire({this.token, this.utilisateur});

  String? token;
  Utilisateur? utilisateur;

  @override
  Future<String?> lireToken() async => token;

  @override
  Future<Utilisateur?> lireUtilisateur() async => utilisateur;

  @override
  Future<void> enregistrer(String token, Utilisateur utilisateur) async {
    this.token = token;
    this.utilisateur = utilisateur;
  }

  @override
  Future<void> enregistrerUtilisateur(Utilisateur utilisateur) async {
    this.utilisateur = utilisateur;
  }

  @override
  Future<void> effacer() async {
    token = null;
    utilisateur = null;
  }
}

/// Stockage local en mémoire. Le même objet passé à deux AppServices simule une
/// application fermée puis rouverte sur le même téléphone.
class StockageMemoire implements StockageLocal {
  final Map<String, Object> valeurs = {};

  /// Vrai : les écritures échouent (téléphone plein).
  bool plein = false;

  @override
  Future<List<String>> cles(String prefixe) async =>
      valeurs.keys.where((c) => c.startsWith(prefixe)).toList();

  @override
  Future<Object?> lire(String cle) async => valeurs[cle];

  @override
  Future<void> ecrire(Map<String, Object> valeurs) async {
    if (plein) throw StateError('téléphone plein');
    this.valeurs.addAll(valeurs);
  }

  @override
  Future<void> supprimer(Iterable<String> cles) async => cles.toList().forEach(valeurs.remove);
}

/// JWT factice (signature non vérifiée par l'application) expirant à [exp].
String jwtExpirantLe(DateTime exp) {
  String partie(Map<String, dynamic> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final secondes = exp.toUtc().millisecondsSinceEpoch ~/ 1000;
  return '${partie({'alg': 'HS256'})}.${partie({'sub': 'bob@gmao.fr', 'exp': secondes})}.signature';
}

String jwtValide() => jwtExpirantLe(DateTime.now().add(const Duration(hours: 2)));

String jwtExpire() => jwtExpirantLe(DateTime.now().subtract(const Duration(minutes: 1)));

Map<String, dynamic> jsonUtilisateur({int id = 2, String role = 'TECHNICIEN'}) => {
      'id': id,
      'nom': role == 'TECHNICIEN' ? 'Bob Dupont' : 'Alice Martin',
      'email': role == 'TECHNICIEN' ? 'bob@gmao.fr' : 'alice@gmao.fr',
      'role': role,
      'actif': true,
    };

Utilisateur bob() => Utilisateur.fromJson(jsonUtilisateur());

/// Corps de réponse JSON encodé en UTF-8 (comme Spring Boot).
List<int> corpsJson(Object donnees) => utf8.encode(jsonEncode(donnees));

/// Faux backend : /auth/me, la liste [interventions], /demarrer, et pour la
/// fiche /detail, /cloturer et le stock du véhicule.
class FauxBackend {
  FauxBackend(this.interventions);

  List<Map<String, dynamic>> interventions;
  final List<String> appels = [];

  /// Si non null, toutes les requêtes de liste échouent (pas de réseau).
  bool horsReseau = false;

  List<Map<String, dynamic>> stock = [];

  /// Réponse à /demarrer (par défaut : passe l'intervention EN_COURS).
  Future<http.Response> Function(int id)? demarrer;

  /// Champs ajoutés à la réponse de /detail (compteRendu, historique…).
  Map<String, dynamic> detail = {};

  /// Corps reçus par /cloturer.
  final List<Map<String, dynamic>> clotures = [];

  /// Réponse à /cloturer (par défaut : enregistre et passe REALISE).
  Future<http.Response> Function(int id, Map<String, dynamic> corps)? cloturer;

  /// Enregistre la clôture comme le vrai backend.
  http.Response enregistrerCloture(int id, Map<String, dynamic> corps) {
    final cible = interventions.firstWhere((i) => i['id'] == id);
    if (cible['statut'] == 'REALISE') {
      return reponse({'message': 'Cette intervention est déjà clôturée.'}, 400);
    }
    cible['statut'] = 'REALISE';
    cible['dateFin'] = DateTime.now().toIso8601String();
    detail = {
      ...detail,
      'compteRendu': corps['compteRendu'],
      'checklist': corps['checklist'],
      'signaturePresente': true,
      'nombrePhotos': (corps['photos'] as List).length,
      'piecesUtilisees': [
        for (final p in corps['pieces'] as List)
          {'pieceId': p['pieceId'], 'quantite': p['quantite'], 'nom': 'Joint', 'reference': 'JT-1'},
      ],
    };
    return reponse(cible);
  }

  late final MockClient client = MockClient((requete) async {
    final chemin = requete.url.path;
    appels.add('${requete.method} $chemin');
    if (horsReseau) throw http.ClientException('hors ligne');
    if (chemin == '/api/auth/me') return reponse(jsonUtilisateur());
    if (chemin == '/api/interventions/technicien/2') return reponse(interventions);
    final demarrage = RegExp(r'^/api/interventions/(\d+)/demarrer$').firstMatch(chemin);
    if (demarrage != null) {
      final id = int.parse(demarrage.group(1)!);
      if (demarrer != null) return demarrer!(id);
      final cible = interventions.firstWhere((i) => i['id'] == id);
      cible['statut'] = 'EN_COURS';
      return reponse(cible);
    }
    final fiche = RegExp(r'^/api/interventions/(\d+)/(detail|cloturer)$').firstMatch(chemin);
    if (fiche != null) {
      final id = int.parse(fiche.group(1)!);
      if (fiche.group(2) == 'detail') {
        return reponse({
          'intervention': interventions.firstWhere((i) => i['id'] == id),
          ...detail,
        });
      }
      final corps = jsonDecode(requete.body) as Map<String, dynamic>;
      clotures.add(corps);
      return cloturer != null ? cloturer!(id, corps) : enregistrerCloture(id, corps);
    }
    if (chemin == '/api/stock/vehicules/technicien/2') return reponse(stock);
    return reponse({'message': 'Adresse inconnue : $chemin'}, 404);
  });

  static http.Response reponse(Object corps, [int statut = 200]) =>
      http.Response.bytes(corpsJson(corps), statut);
}

Map<String, dynamic> inter(
  int id,
  String titre, {
  int jours = 0,
  int heure = 12,
  String statut = 'A_FAIRE',
  String? gps = '45.7640,4.8357',
}) {
  final n = DateTime.now();
  return {
    'id': id,
    'titre': titre,
    'statut': statut,
    'type': 'PREVENTIF',
    'dateDebut': DateTime(n.year, n.month, n.day + jours, heure).toIso8601String(),
    'dureeEstimee': 60,
    'equipementNom': 'Compresseur A1',
    'siteNom': 'Usine Nord',
    'siteAdresse': '12 rue de la Forge, 75001 Paris',
    'siteGps': gps,
    'clientNom': 'Industrie Alpha',
  };
}
