import 'dart:convert';

import 'package:custom_rr/data/freshness_repository.dart';
import 'package:custom_rr/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Unit tests for [FreshnessRepository] payload parsing. Uses
/// [FreshnessRepository.load]'s `overrideJson` hook so the tests stay
/// hermetic (no rootBundle, no HTTP, no SharedPreferences IO).
void main() {
  const String samplePayload = '''
{
  "entries": {
    "lineageos": {
      "status": "active",
      "lastBuild": "2026-05-20",
      "daysAgo": 3,
      "version": "21",
      "source": "https://example.test/lineageos"
    },
    "oldrom": {
      "status": "abandoned",
      "lastBuild": "2018-03-01",
      "daysAgo": 2900,
      "version": "8.1",
      "source": "https://example.test/oldrom"
    },
    "partial": {
      "status": "stale"
    }
  }
}
''';

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await FreshnessRepository.instance.load(overrideJson: samplePayload);
  });

  final FreshnessRepository repo = FreshnessRepository.instance;

  test('parses active entry with all fields', () {
    final FreshnessInfo info = repo.forId('lineageos');
    expect(info.status, FreshnessStatus.active);
    expect(info.lastBuild, '2026-05-20');
    expect(info.daysAgo, 3);
    expect(info.version, '21');
    expect(info.source, 'https://example.test/lineageos');
  });

  test('parses abandoned entry', () {
    final FreshnessInfo info = repo.forId('oldrom');
    expect(info.status, FreshnessStatus.abandoned);
    expect(info.daysAgo, 2900);
  });

  test('tolerates partial entries (missing optional fields)', () {
    final FreshnessInfo info = repo.forId('partial');
    expect(info.status, FreshnessStatus.stale);
    expect(info.lastBuild, '');
    expect(info.daysAgo, -1);
    expect(info.version, '');
    expect(info.source, '');
  });

  test('unknown id returns FreshnessInfo.unknown sentinel', () {
    final FreshnessInfo info = repo.forId('does-not-exist');
    expect(info.status, FreshnessStatus.unknown);
    expect(info, same(FreshnessInfo.unknown));
  });

  group('FreshnessInfo.relativeBuilt', () {
    test('today / yesterday / days', () {
      expect(_info(daysAgo: 0).relativeBuilt, 'today');
      expect(_info(daysAgo: 1).relativeBuilt, 'yesterday');
      expect(_info(daysAgo: 5).relativeBuilt, '5 days ago');
      expect(_info(daysAgo: 29).relativeBuilt, '29 days ago');
    });

    test('months', () {
      expect(_info(daysAgo: 30).relativeBuilt, '1 month ago');
      expect(_info(daysAgo: 60).relativeBuilt, '2 months ago');
      expect(_info(daysAgo: 200).relativeBuilt, '7 months ago');
    });

    test('years', () {
      expect(_info(daysAgo: 365).relativeBuilt, '1 year ago');
      expect(_info(daysAgo: 800).relativeBuilt, '2 years ago');
    });

    test('negative is unknown', () {
      expect(_info(daysAgo: -1).relativeBuilt, 'unknown');
    });
  });

  group('FreshnessStatus.parse', () {
    test('canonical values', () {
      expect(FreshnessStatus.parse('active'), FreshnessStatus.active);
      expect(FreshnessStatus.parse('stale'), FreshnessStatus.stale);
      expect(FreshnessStatus.parse('abandoned'), FreshnessStatus.abandoned);
    });
    test('null / unrecognised fall back to unknown', () {
      expect(FreshnessStatus.parse(null), FreshnessStatus.unknown);
      expect(FreshnessStatus.parse(''), FreshnessStatus.unknown);
      expect(FreshnessStatus.parse('garbage'), FreshnessStatus.unknown);
    });
  });

  _remoteFetchTests();
}

FreshnessInfo _info({required int daysAgo}) => FreshnessInfo(
      status: FreshnessStatus.active,
      lastBuild: '',
      daysAgo: daysAgo,
      version: '',
      source: '',
    );

// ---------------------------------------------------------------------------
// Remote fetch tests
// ---------------------------------------------------------------------------

const String _remotePayload = '''
{
  "_generatedAt": "2026-01-15T12:00:00Z",
  "entries": {
    "lineageos": {
      "status": "active",
      "lastBuild": "2026-01-14",
      "daysAgo": 1,
      "version": "21",
      "source": "https://lineageos.org"
    }
  }
}
''';

FreshnessRepository _repo({
  Future<http.Response> Function(http.Request)? handler,
}) =>
    FreshnessRepository.forTesting(
      client: handler == null ? null : MockClient(handler),
    );

void _remoteFetchTests() {
group('FreshnessRepository remote fetch', () {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('successful fetch applies data and sets fetchStatus to ok', () async {
    final repo = _repo(handler: (_) async => http.Response(_remotePayload, 200));
    await repo.load(overrideJson: '{"entries": {}}');
    expect(repo.forId('lineageos').status, FreshnessStatus.unknown);

    await repo.refresh();

    expect(repo.fetchStatus, FreshnessFetchStatus.ok);
    expect(repo.hasCachedPayload, isTrue);
    expect(repo.forId('lineageos').status, FreshnessStatus.active);
  });

  test('generatedAt is parsed from the remote payload', () async {
    final repo = _repo(handler: (_) async => http.Response(_remotePayload, 200));
    await repo.load(overrideJson: '{"entries": {}}');
    await repo.refresh();

    expect(repo.generatedAt, DateTime.parse('2026-01-15T12:00:00Z'));
  });

  test('non-2xx response sets fetchStatus to failed', () async {
    final repo = _repo(handler: (_) async => http.Response('error', 500));
    await repo.load(overrideJson: '{"entries": {}}');
    await repo.refresh();

    expect(repo.fetchStatus, FreshnessFetchStatus.failed);
    expect(repo.hasCachedPayload, isFalse);
  });

  test('fetchStatus transitions idle -> loading -> ok', () async {
    final repo = _repo(handler: (_) async => http.Response(_remotePayload, 200));
    await repo.load(overrideJson: '{"entries": {}}');
    expect(repo.fetchStatus, FreshnessFetchStatus.idle);

    final statuses = <FreshnessFetchStatus>[];
    repo.addListener(() => statuses.add(repo.fetchStatus));

    await repo.refresh();

    expect(statuses, [FreshnessFetchStatus.loading, FreshnessFetchStatus.ok]);
  });

  test('successful fetch writes payload to SharedPreferences', () async {
    final repo = _repo(handler: (_) async => http.Response(_remotePayload, 200));
    await repo.load(overrideJson: '{"entries": {}}');
    await repo.refresh();

    final sp = await SharedPreferences.getInstance();
    final cached = sp.getString('freshness_json_v1');
    expect(cached, isNotNull);
    expect(json.decode(cached!)['entries'], contains('lineageos'));
  });

  test('failed fetch does not overwrite the SharedPreferences cache', () async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('freshness_json_v1', _remotePayload);

    final repo = _repo(handler: (_) async => http.Response('error', 503));
    await repo.load(overrideJson: '{"entries": {}}');
    await repo.refresh();

    expect(sp.getString('freshness_json_v1'), _remotePayload);
  });

  test('retry succeeds on the second attempt', () async {
    var calls = 0;
    final repo = _repo(handler: (_) async {
      calls++;
      if (calls == 1) return http.Response('error', 503);
      return http.Response(_remotePayload, 200);
    });
    await repo.load(overrideJson: '{"entries": {}}');
    await repo.refresh();

    expect(repo.fetchStatus, FreshnessFetchStatus.ok);
    expect(calls, 2);
  });

  test('all retries exhausted sets fetchStatus to failed', () async {
    final repo = _repo(handler: (_) async => http.Response('error', 500));
    await repo.load(overrideJson: '{"entries": {}}');
    await repo.refresh();

    expect(repo.fetchStatus, FreshnessFetchStatus.failed);
  });
});
}
