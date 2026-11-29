import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import 'catalog_repository.dart';

/// Phones the user asked to hear about once a project starts building for
/// them. Stored on the phone only; the check runs against each catalog
/// refresh, so no account or notification permission is involved.
class WatchedDevicesRepository extends ChangeNotifier {
  WatchedDevicesRepository._();
  static final WatchedDevicesRepository instance = WatchedDevicesRepository._();

  static const String _prefsKey = 'watched_uncovered_v1';

  /// codename (lowercase) -> display label.
  final Map<String, String> _watched = <String, String>{};
  SharedPreferences? _prefs;
  bool _loaded = false;

  Map<String, String> get watched => Map<String, String>.unmodifiable(_watched);

  Future<void> load() async {
    if (_loaded) return;
    _prefs = await SharedPreferences.getInstance();
    for (final String item in _prefs!.getStringList(_prefsKey) ?? <String>[]) {
      final int i = item.indexOf('|');
      if (i > 0) _watched[item.substring(0, i)] = item.substring(i + 1);
    }
    _loaded = true;
    notifyListeners();
  }

  bool isWatched(String codename) =>
      _watched.containsKey(codename.trim().toLowerCase());

  Future<void> watch(String codename, String label) async {
    final String key = codename.trim().toLowerCase();
    if (key.isEmpty) return;
    _watched[key] = label.trim().isEmpty ? codename : label.trim();
    await _persist();
    notifyListeners();
  }

  Future<void> unwatch(String codename) async {
    if (_watched.remove(codename.trim().toLowerCase()) == null) return;
    await _persist();
    notifyListeners();
  }

  /// Watched phones the catalog now covers, with the catalog match.
  List<({String label, DeviceRef ref})> nowCovered(CatalogRepository catalog) {
    return <({String label, DeviceRef ref})>[
      for (final MapEntry<String, String> e in _watched.entries)
        if (catalog.deviceRefByCodenameOnly(e.key) case final DeviceRef ref)
          (label: e.value, ref: ref),
    ];
  }

  Future<void> _persist() async {
    await _prefs?.setStringList(
      _prefsKey,
      <String>[for (final MapEntry<String, String> e in _watched.entries) '${e.key}|${e.value}'],
    );
  }

  @visibleForTesting
  void debugReset() {
    _watched.clear();
    _loaded = false;
    _prefs = null;
  }
}
