import 'dart:convert';

/// Lecture (sans vérification de signature) de la date d'expiration d'un JWT.
///
/// Le backend n'envoie pas de 401 sur la plupart des routes tant qu'elles
/// restent ouvertes : l'application vérifie donc elle-même le champ « exp »
/// du token pour savoir si la session a expiré.
class Jwt {
  Jwt._();

  /// Date d'expiration (UTC), ou null si le token est illisible ou sans « exp ».
  static DateTime? expiration(String token) {
    final parties = token.split('.');
    if (parties.length != 3) return null;
    try {
      final charge = utf8.decode(base64Url.decode(base64Url.normalize(parties[1])));
      final donnees = jsonDecode(charge);
      if (donnees is! Map<String, dynamic>) return null;
      final exp = donnees['exp'];
      if (exp is! num) return null;
      return DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000, isUtc: true);
    } catch (_) {
      return null;
    }
  }

  /// Vrai si le token est expiré ou illisible (dans ce cas on le considère
  /// invalide : mieux vaut redemander la connexion qu'envoyer un token faux).
  static bool estExpire(String token, {DateTime? maintenant}) {
    final exp = expiration(token);
    if (exp == null) return true;
    return !(maintenant ?? DateTime.now().toUtc()).isBefore(exp);
  }
}
