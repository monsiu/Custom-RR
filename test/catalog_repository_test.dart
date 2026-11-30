import 'dart:convert';

import 'package:custom_rr/data/catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

const String _catalog = '''
{
  "roms": [
    {
      "id": "lineage",
      "name": "LineageOS",
      "headerAsset": "images/lineageos.png",
      "shortTagline": "Free open-source Android.",
      "description": [], "features": [], "screenshots": [],
      "devices": [
        {"brand": "Google", "model": "Pixel 6", "codename": "oriole"},
        {"brand": "Google", "model": "Pixel 7", "codename": "panther"}
      ],
      "downloadUrl": "https://lineageos.org"
    },
    {
      "id": "graphene",
      "name": "GrapheneOS",
      "headerAsset": "images/grapheneos.png",
      "shortTagline": "Security-focused Android.",
      "description": [], "features": [], "screenshots": [],
      "devices": [
        {"brand": "Google", "model": "Pixel 6", "codename": "oriole"}
      ],
      "downloadUrl": "https://grapheneos.org"
    }
  ],
  "recoveries": [
    {
      "id": "twrp",
      "name": "TWRP",
      "headerAsset": "images/twrp.png",
      "shortTagline": "Team Win Recovery.",
      "description": [], "features": [], "screenshots": [],
      "devices": [
        {"brand": "Google", "model": "Pixel 6", "codename": "oriole"}
      ],
      "downloadUrl": "https://twrp.me"
    }
  ],
  "devices": [
    {"name": "Google", "imageAsset": "images/google.png"}
  ]
}
''';

// A payload with only roms — missing recoveries / devices sections.
const String _romsOnly = '''
{
  "roms": [
    {
      "id": "lineage",
      "name": "LineageOS",
      "headerAsset": "images/lineageos.png",
      "shortTagline": "Free open-source Android.",
      "description": [], "features": [], "screenshots": [],
      "devices": [],
      "downloadUrl": "https://lineageos.org"
    }
  ]
}
''';

http.Response _jsonResponse(String body, {int status = 200}) =>
    http.Response(body, status);

CatalogRepository _repo({
  Future<http.Response> Function(http.Request)? handler,
}) =>
    CatalogRepository.forTesting(
      clientFactory: handler == null ? null : () => MockClient(handler),
    );

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('load(overrideJson:)', () {
    test('populates roms, recoveries, and devices', () async {
      final repo = _repo();
      await repo.load(overrideJson: _catalog);

      expect(repo.roms, hasLength(2));
      expect(repo.recoveries, hasLength(1));
      expect(repo.devices, hasLength(1));
      expect(repo.isLoaded, isTrue);
    });

    test('romById finds the correct entry', () async {
      final repo = _repo();
      await repo.load(overrideJson: _catalog);

      expect(repo.romById('lineage')?.name, 'LineageOS');
      expect(repo.romById('graphene')?.name, 'GrapheneOS');
      expect(repo.romById('unknown'), isNull);
    });

    test('recoveryById finds the correct entry', () async {
      final repo = _repo();
      await repo.load(overrideJson: _catalog);

      expect(repo.recoveryById('twrp')?.name, 'TWRP');
      expect(repo.recoveryById('unknown'), isNull);
    });

    test('romsForDevice filters by manufacturer', () async {
      final repo = _repo();
      await repo.load(overrideJson: _catalog);

      final roms = repo.romsForDevice('Google');
      expect(roms.map((e) => e.id), containsAll(['lineage', 'graphene']));
      expect(repo.romsForDevice('Samsung'), isEmpty);
    });

    test('modelsForDevice deduplicates and sorts alphabetically', () async {
      final repo = _repo();
      await repo.load(overrideJson: _catalog);

      // lineage lists Pixel 6 + Pixel 7; graphene lists Pixel 6 again.
      final models = repo.modelsForDevice('Google');
      expect(models.map((d) => d.model), ['Pixel 6', 'Pixel 7']);
    });

    test('romsForCodename filters by (brand, codename)', () async {
      final repo = _repo();
      await repo.load(overrideJson: _catalog);

      final roms = repo.romsForCodename('Google', 'oriole');
      expect(roms.map((e) => e.id), containsAll(['lineage', 'graphene']));
    });

    test('deviceRefByCodename returns the first matching ref', () async {
      final repo = _repo();
      await repo.load(overrideJson: _catalog);

      final ref = repo.deviceRefByCodename('Google', 'oriole');
      expect(ref?.model, 'Pixel 6');
      expect(repo.deviceRefByCodename('Google', 'nope'), isNull);
    });
  });

  group('_applyParsed overlay semantics', () {
    test('a payload without recoveries leaves existing recoveries intact', () async {
      final repo = _repo();
      // Prime with the full catalog (1 recovery).
      await repo.load(overrideJson: _catalog);
      expect(repo.recoveries, hasLength(1));

      // Apply a roms-only payload — recoveries section is absent.
      await repo.load(overrideJson: _romsOnly);
      expect(repo.roms, hasLength(1));
      expect(repo.recoveries, hasLength(1), reason: 'should not have been wiped');
    });

    test('a full payload overwrites all sections', () async {
      final repo = _repo();
      await repo.load(overrideJson: _catalog);
      expect(repo.roms, hasLength(2));

      // Load a full payload with just one ROM.
      await repo.load(overrideJson: _romsOnly);
      expect(repo.roms, hasLength(1));
    });
  });

  group('remote fetch via refresh()', () {
    test('successful fetch applies data and sets fetchStatus to ok', () async {
      final repo = _repo(
        handler: (_) async => _jsonResponse(_catalog),
      );
      await repo.load(overrideJson: '{"roms": []}');
      expect(repo.roms, isEmpty);

      await repo.refresh();

      expect(repo.fetchStatus, CatalogFetchStatus.ok);
      expect(repo.hasCachedPayload, isTrue);
      expect(repo.roms, hasLength(2));
    });

    test('non-2xx response sets fetchStatus to failed', () async {
      final repo = _repo(
        handler: (_) async => http.Response('Not Found', 404),
      );
      await repo.load(overrideJson: '{"roms": []}');

      await repo.refresh();

      expect(repo.fetchStatus, CatalogFetchStatus.failed);
      expect(repo.hasCachedPayload, isFalse);
    });

    test('fetchStatus starts idle and transitions through loading to ok', () async {
      final repo = _repo(
        handler: (_) async => _jsonResponse(_catalog),
      );
      await repo.load(overrideJson: '{"roms": []}');
      expect(repo.fetchStatus, CatalogFetchStatus.idle);

      final statuses = <CatalogFetchStatus>[];
      repo.addListener(() => statuses.add(repo.fetchStatus));

      await repo.refresh();

      expect(statuses, [CatalogFetchStatus.loading, CatalogFetchStatus.ok]);
    });

    test('successful fetch writes the payload to SharedPreferences', () async {
      final repo = _repo(
        handler: (_) async => _jsonResponse(_catalog),
      );
      await repo.load(overrideJson: '{"roms": []}');
      await repo.refresh();

      final sp = await SharedPreferences.getInstance();
      final cached = sp.getString('catalog_json_v2');
      expect(cached, isNotNull);
      expect(json.decode(cached!)['roms'], hasLength(2));
    });

    test('failed fetch does not overwrite the SharedPreferences cache', () async {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('catalog_json_v2', _catalog);

      final repo = _repo(
        handler: (_) async => http.Response('error', 500),
      );
      await repo.load(overrideJson: '{"roms": []}');
      await repo.refresh();

      // Cache should still hold the original value.
      expect(sp.getString('catalog_json_v2'), _catalog);
    });

    test('retry succeeds on the second attempt', () async {
      var calls = 0;
      final repo = _repo(
        handler: (_) async {
          calls++;
          if (calls == 1) return http.Response('error', 503);
          return _jsonResponse(_catalog);
        },
      );
      await repo.load(overrideJson: '{"roms": []}');
      await repo.refresh();

      expect(repo.fetchStatus, CatalogFetchStatus.ok);
      expect(calls, 2);
    });

    test('all retries exhausted sets fetchStatus to failed', () async {
      final repo = _repo(
        handler: (_) async => http.Response('error', 500),
      );
      await repo.load(overrideJson: '{"roms": []}');
      await repo.refresh();

      expect(repo.fetchStatus, CatalogFetchStatus.failed);
    });
  });
}
