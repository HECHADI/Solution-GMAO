import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/intervention.dart';

/// Ouvre un lien dans une autre application. Renvoie false si rien ne l'ouvre.
typedef OuvreurLien = Future<bool> Function(Uri lien);

/// Ouvre l'application de cartes du téléphone avec l'itinéraire vers le site.
///
/// - Android : lien d'itinéraire Google Maps (l'application s'ouvre si elle est
///   installée, sinon le navigateur), puis, si rien ne répond, lien « geo: »
///   compris par les autres applications de cartes ;
/// - iOS : Plans (Apple) ;
/// - web : Google Maps dans un nouvel onglet.
///
/// Aucune déclaration n'est nécessaire dans AndroidManifest.xml ni Info.plist :
/// elles ne servent qu'à canLaunchUrl(), qui n'est pas utilisé ici.
class ItineraireService {
  ItineraireService({OuvreurLien? ouvrirLien}) : _ouvrirLien = ouvrirLien ?? _ouvrirAilleurs;

  final OuvreurLien _ouvrirLien;

  static Future<bool> _ouvrirAilleurs(Uri lien) =>
      launchUrl(lien, mode: LaunchMode.externalApplication);

  /// Destination : coordonnées GPS du site ("lat,lng"), ou son adresse si les
  /// coordonnées sont absentes ou incorrectes. Null si le site n'a ni l'un ni l'autre.
  static String? destination(Intervention i) {
    final lat = i.latitude;
    final lng = i.longitude;
    if (lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180) {
      return '$lat,$lng';
    }
    return i.siteAdresse;
  }

  /// Liens à essayer dans l'ordre.
  @visibleForTesting
  static List<Uri> liens(String destination, {required TargetPlatform plateforme, required bool web}) {
    final googleMaps = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': destination,
    });
    if (web) return [googleMaps];
    if (plateforme == TargetPlatform.iOS) {
      return [
        Uri.https('maps.apple.com', '/', {'daddr': destination}),
        googleMaps,
      ];
    }
    return [
      googleMaps,
      Uri.parse('geo:0,0?q=${Uri.encodeComponent(destination)}'),
    ];
  }

  /// Renvoie false si aucune application n'a pu s'ouvrir.
  Future<bool> ouvrir(Intervention intervention) async {
    final cible = destination(intervention);
    if (cible == null) return false;
    for (final lien in liens(cible, plateforme: defaultTargetPlatform, web: kIsWeb)) {
      try {
        if (await _ouvrirLien(lien)) return true;
      } catch (_) {
        // Aucune application pour ce lien : on essaie le suivant.
      }
    }
    return false;
  }
}
