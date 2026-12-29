import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:path_provider/path_provider.dart';

/// Petite base clé → valeur sur le téléphone. Une valeur est un texte
/// ([String], du JSON) ou des octets ([Uint8List], une photo).
///
/// Les clés ne contiennent que des caractères ASCII (limite de Hive).
abstract interface class StockageLocal {
  Future<List<String>> cles(String prefixe);
  Future<Object?> lire(String cle);

  /// Ne se termine que lorsque les données sont réellement écrites ; lève une
  /// erreur sinon (téléphone plein…).
  Future<void> ecrire(Map<String, Object> valeurs);
  Future<void> supprimer(Iterable<String> cles);
}

/// Fichier dans le dossier privé de l'application (Android, iOS), IndexedDB
/// sur le web. Les valeurs restent sur le disque : les photos n'occupent pas
/// la mémoire tant qu'on ne les lit pas.
class StockageHive implements StockageLocal {
  /// [dossier] : pour les tests ; sinon le dossier privé de l'application.
  StockageHive({this.dossier});

  final String? dossier;
  Future<LazyBox<Object>>? _ouverture;

  Future<LazyBox<Object>> _boite() => _ouverture ??= _ouvrir();

  Future<LazyBox<Object>> _ouvrir() async {
    try {
      if (!kIsWeb) Hive.init(dossier ?? (await getApplicationSupportDirectory()).path);
      return await Hive.openLazyBox<Object>('gmao');
    } catch (_) {
      _ouverture = null; // on réessaiera au prochain accès
      rethrow;
    }
  }

  @override
  Future<List<String>> cles(String prefixe) async => (await _boite())
      .keys
      .whereType<String>()
      .where((cle) => cle.startsWith(prefixe))
      .toList();

  @override
  Future<Object?> lire(String cle) async => (await _boite()).get(cle);

  @override
  Future<void> ecrire(Map<String, Object> valeurs) async {
    final boite = await _boite();
    await boite.putAll(valeurs);
    await boite.flush();
  }

  @override
  Future<void> supprimer(Iterable<String> cles) async => (await _boite()).deleteAll(cles);
}
