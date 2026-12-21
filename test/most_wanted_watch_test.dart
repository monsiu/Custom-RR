import 'dart:convert';
import 'dart:io';

import 'package:custom_rr/data/catalog_repository.dart';
import 'package:custom_rr/data/most_wanted_repository.dart';
import 'package:custom_rr/data/watched_devices_repository.dart';
import 'package:custom_rr/widgets/device_request_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _payload = '''
{
  "_generatedAt": "2026-11-29T00:00:00Z",
  "total": 268,
  "devices": {
    "dandelion": {"rank": 1, "votes": 6, "issue": 448},
    "rmx2156": {"rank": 10, "votes": 3, "issue": 138},
    "mi439": {"rank": 40, "votes": 1}
  }
}
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MostWantedRepository', () {
    test('looks up a codename directly and through fallbacks', () {
      final MostWantedRepository repo = MostWantedRepository()..apply(_payload);
      expect(repo.total, 268);
      expect(repo.entryFor('dandelion')?.rank, 1);
      expect(repo.entryFor('DANDELION')?.votes, 6);
      // realme regional suffix and unified-build alias.
      expect(repo.entryFor('rmx2156l1')?.rank, 10);
      expect(repo.entryFor('olive')?.rank, 40);
      expect(repo.entryFor('mi439')?.issue, isNull);
      expect(repo.entryFor('oriole'), isNull);
      expect(repo.entryFor(''), isNull);
      expect(repo.entryFor(null), isNull);
    });

    test('a malformed payload keeps the previous data', () {
      final MostWantedRepository repo = MostWantedRepository()..apply(_payload);
      repo.apply('not json');
      repo.apply('{"devices": {"x": {"rank": "nope"}}}');
      expect(repo.entryFor('dandelion')?.rank, 1);
    });

    test('load fetches, caches, and survives going offline', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MostWantedRepository online = MostWantedRepository(
        client: MockClient((http.Request r) async => http.Response(_payload, 200)),
      );
      await online.load();
      expect(online.entryFor('dandelion')?.votes, 6);

      final MostWantedRepository offline = MostWantedRepository(
        client: MockClient((http.Request r) async => throw const SocketException('offline')),
      );
      await offline.load();
      expect(offline.entryFor('dandelion')?.votes, 6, reason: 'served from cache');
    });

    test('a 404 before the first publish keeps the bundled fallback', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final Map<String, dynamic> bundled = json.decode(
        await rootBundle.loadString('assets/most_wanted.json'),
      ) as Map<String, dynamic>;
      final Map<String, dynamic> devices =
          bundled['devices'] as Map<String, dynamic>;
      final String codename = devices.keys.first;
      final Map<String, dynamic> expected =
          devices[codename] as Map<String, dynamic>;
      final MostWantedRepository repo = MostWantedRepository(
        client: MockClient((http.Request r) async => http.Response('404', 404)),
      );
      await repo.load();
      expect(repo.entryFor(codename)?.rank, expected['rank']);
      expect(repo.entryFor(codename)?.votes, expected['votes']);
    });

    test('mostWantedLine wording', () {
      expect(
        mostWantedLine(const MostWantedEntry(rank: 4, votes: 5), 268),
        '#4 of 268 on the most-wanted list, 5 votes so far.',
      );
      expect(
        mostWantedLine(const MostWantedEntry(rank: 1, votes: 1), 0),
        '#1 on the most-wanted list, 1 vote so far.',
      );
    });

    test('the published JSON shape matches what the app parses', () {
      // tool/most_wanted.mjs writes {_generatedAt, total, devices:{cn:{rank,votes,issue}}}.
      final Map<String, dynamic> root = json.decode(_payload) as Map<String, dynamic>;
      expect(root.keys, containsAll(<String>['_generatedAt', 'total', 'devices']));
    });
  });

  group('WatchedDevicesRepository', () {
    setUpAll(() async {
      final String catalog = File('assets/catalog.json').readAsStringSync();
      await CatalogRepository.instance.load(overrideJson: catalog);
    });

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      WatchedDevicesRepository.instance.debugReset();
    });

    test('watch, persist and unwatch', () async {
      final WatchedDevicesRepository repo = WatchedDevicesRepository.instance;
      await repo.load();
      await repo.watch('Fogona', 'motorola moto g play - 2024');
      expect(repo.isWatched('fogona'), isTrue);

      repo.debugReset();
      await repo.load();
      expect(repo.isWatched('fogona'), isTrue, reason: 'restored from prefs');
      expect(repo.watched['fogona'], 'motorola moto g play - 2024');

      await repo.unwatch('FOGONA');
      expect(repo.isWatched('fogona'), isFalse);
    });

    test('nowCovered only reports phones the catalog has', () async {
      final WatchedDevicesRepository repo = WatchedDevicesRepository.instance;
      await repo.load();
      await repo.watch('oriole', 'Pixel 6');
      await repo.watch('fogona', 'moto g play 2024');
      final List<String> covered = repo
          .nowCovered(CatalogRepository.instance)
          .map((h) => h.label)
          .toList();
      expect(covered, <String>['Pixel 6']);
    });

    test('empty codenames are ignored', () async {
      final WatchedDevicesRepository repo = WatchedDevicesRepository.instance;
      await repo.load();
      await repo.watch('  ', 'nothing');
      expect(repo.watched, isEmpty);
    });
  });
}
