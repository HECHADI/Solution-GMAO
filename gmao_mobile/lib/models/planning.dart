import 'intervention.dart';

/// Répartition des interventions du technicien dans les onglets de l'accueil.
///
/// - Aujourd'hui : tout ce qui est prévu ce jour, quel que soit le statut,
///   trié par heure ; précédé des interventions [enRetard] (prévues un jour
///   précédent et toujours pas réalisées), pour qu'elles ne disparaissent pas.
/// - À venir : non réalisées, prévues à partir de demain. Celles qui n'ont
///   pas encore de date sont à la fin.
/// - Terminées : statut REALISE, la dernière clôturée en premier.
///
/// Une intervention réalisée aujourd'hui est donc visible dans
/// « Aujourd'hui » (en vert) et dans « Terminées ».
class Planning {
  Planning._({
    required this.enRetard,
    required this.aujourdhui,
    required this.aVenir,
    required this.terminees,
  });

  /// [recherche] filtre toutes les listes (voir [correspond]).
  factory Planning.repartir(
    Iterable<Intervention> interventions, {
    required DateTime maintenant,
    String recherche = '',
  }) {
    final jour = DateTime(maintenant.year, maintenant.month, maintenant.day);
    // DateTime(…, day + 1) et non add(24 h) : juste aussi aux changements d'heure.
    final demain = DateTime(maintenant.year, maintenant.month, maintenant.day + 1);

    final enRetard = <Intervention>[];
    final aujourdhui = <Intervention>[];
    final aVenir = <Intervention>[];
    final terminees = <Intervention>[];

    for (final i in interventions) {
      if (!correspond(i, recherche)) continue;
      final debut = i.dateDebut;
      if (i.estRealisee) terminees.add(i);

      if (debut != null && !debut.isBefore(jour) && debut.isBefore(demain)) {
        aujourdhui.add(i);
      } else if (!i.estRealisee) {
        if (debut != null && debut.isBefore(jour)) {
          enRetard.add(i);
        } else {
          aVenir.add(i);
        }
      }
    }

    enRetard.sort(_parDate);
    aujourdhui.sort(_parDate);
    aVenir.sort(_parDate);
    terminees.sort((a, b) => _comparer(
          a,
          a.dateFin ?? a.dateDebut,
          b,
          b.dateFin ?? b.dateDebut,
          recentEnPremier: true,
        ));

    return Planning._(
      enRetard: enRetard,
      aujourdhui: aujourdhui,
      aVenir: aVenir,
      terminees: terminees,
    );
  }

  final List<Intervention> enRetard;
  final List<Intervention> aujourdhui;
  final List<Intervention> aVenir;
  final List<Intervention> terminees;

  /// Recherche simple, sans tenir compte des accents ni des majuscules.
  /// Chaque mot saisi doit se trouver dans le titre, le client, le site,
  /// l'adresse, l'équipement ou son numéro de série.
  static bool correspond(Intervention i, String recherche) {
    final mots = _normaliser(recherche).split(' ').where((m) => m.isNotEmpty);
    if (mots.isEmpty) return true;
    final texte = _normaliser([
      i.titre,
      i.clientNom,
      i.siteNom,
      i.siteAdresse ?? '',
      i.equipementNom ?? '',
      i.equipementNumeroSerie ?? '',
    ].join(' '));
    return mots.every(texte.contains);
  }

  static int _parDate(Intervention a, Intervention b) =>
      _comparer(a, a.dateDebut, b, b.dateDebut);

  /// Sans date toujours en dernier ; à date égale, par numéro (List.sort n'est
  /// pas stable : évite que les cartes changent de place).
  static int _comparer(
    Intervention a,
    DateTime? da,
    Intervention b,
    DateTime? db, {
    bool recentEnPremier = false,
  }) {
    if (da == null && db == null) return a.id.compareTo(b.id);
    if (da == null) return 1;
    if (db == null) return -1;
    final ordre = recentEnPremier ? db.compareTo(da) : da.compareTo(db);
    return ordre != 0 ? ordre : a.id.compareTo(b.id);
  }

  static const Map<String, String> _accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', //
    'ç': 'c',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'î': 'i', 'ï': 'i', 'í': 'i',
    'ô': 'o', 'ö': 'o', 'ó': 'o',
    'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u',
    'ÿ': 'y', 'ñ': 'n', 'œ': 'oe', 'æ': 'ae',
    '’': "'",
  };

  static String _normaliser(String texte) => texte
      .toLowerCase()
      .split('')
      .map((c) => _accents[c] ?? c)
      .join()
      .replaceAll(RegExp(r'\s+'), ' ');
}
