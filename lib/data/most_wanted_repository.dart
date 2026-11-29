import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../util/codename_aliases.dart';

/// Where a not-covered device sits on the public most-wanted list.
@immutable
class MostWantedEntry {
  const MostWantedEntry({required this.rank, required this.votes, this.issue});

  final int rank;
  final int votes;

  /// Newest GitHub request for the device, when there is one.
  final int? issue;
}

/// Weekly most-wanted ranking published by `.github/workflows/most-wanted.yml`
/// as `assets/most_wanted.json` on main. A bundled copy of that file ships
/// with the app as a cold-start fallback; the network version replaces it once
/// a connection is available. When neither is reachable the app shows no rank.
class MostWantedRepository extends ChangeNotifier {
  MostWantedRepository({this.client});

  static final MostWantedRepository instance = MostWantedRepository();

  static const String _cacheKey = 'most_wanted_json_v1';
  static const String _remoteUrl =
      'https://raw.githubusercontent.com/monsiu/Custom-RR/main/assets/most_wanted.json';
  static const Duration _timeout = Duration(seconds: 10);

  /// Injected in tests; the default client is used otherwise.
  final http.Client? client;
  Map<String, MostWantedEntry> _byCodename = const <String, MostWantedEntry>{};
  int _total = 0;
  Future<void>? _loading;

  /// Number of devices on the list, for "#3 of 268" copy.
  int get total => _total;

  /// Loads the cached copy (or the bundled fallback), then refreshes from the
  /// network once per run.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    bool hasPriorData = false;
    try {
      final SharedPreferences sp = await SharedPreferences.getInstance();
      final String? cached = sp.getString(_cacheKey);
      if (cached != null && cached.isNotEmpty) {
        apply(cached);
        hasPriorData = true;
      }
    } on Object {
      // No cache yet.
    }
    // Cold-start offline fallback: bundled copy shipped with the app. It is
    // at most one release old, which is good enough to show a rank on first
    // launch without a network connection.
    if (!hasPriorData) {
      try {
        final String bundled =
            await rootBundle.loadString('assets/most_wanted.json');
        if (bundled.isNotEmpty) apply(bundled);
      } on Object {
        // Bundle missing (desktop builds without the asset, tests).
      }
    }
    try {
      final http.Client c = client ?? http.Client();
      final http.Response resp =
          await c.get(Uri.parse(_remoteUrl)).timeout(_timeout);
      if (resp.statusCode >= 200 && resp.statusCode < 300 && resp.body.isNotEmpty) {
        apply(resp.body);
        final SharedPreferences sp = await SharedPreferences.getInstance();
        await sp.setString(_cacheKey, resp.body);
      }
    } on Object {
      // Offline or not published yet: keep whatever we have.
    }
  }

  /// Parses a published payload. Malformed input leaves the data unchanged.
  @visibleForTesting
  void apply(String source) {
    try {
      final Map<String, dynamic> root = json.decode(source) as Map<String, dynamic>;
      final Map<String, dynamic> devices =
          root['devices'] as Map<String, dynamic>? ?? <String, dynamic>{};
      _byCodename = <String, MostWantedEntry>{
        for (final MapEntry<String, dynamic> e in devices.entries)
          e.key.toLowerCase(): MostWantedEntry(
            rank: (e.value['rank'] as num).toInt(),
            votes: (e.value['votes'] as num).toInt(),
            issue: (e.value['issue'] as num?)?.toInt(),
          ),
      };
      _total = (root['total'] as num?)?.toInt() ?? _byCodename.length;
      notifyListeners();
    } on Object {
      // Ignore a bad payload.
    }
  }

  /// Ranking for [codename], trying the same fallbacks as device detection.
  MostWantedEntry? entryFor(String? codename) {
    if (codename == null || codename.trim().isEmpty) return null;
    for (final String c in codenameCandidates(codename)) {
      final MostWantedEntry? hit = _byCodename[c];
      if (hit != null) return hit;
    }
    return null;
  }
}
