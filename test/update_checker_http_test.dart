import 'dart:convert';

import 'package:custom_rr/data/update_checker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

void _setVersion(String version) {
  PackageInfo.setMockInitialValues(
    appName: 'Custom RR',
    packageName: 'com.example.custom_rr',
    version: version,
    buildNumber: '1',
    buildSignature: '',
  );
}

UpdateChecker _checker(Future<http.Response> Function(http.Request) handler) =>
    UpdateChecker.withClient(MockClient(handler));

Map<String, Object?> _release({
  String tag = 'v2.0.0',
  String? name,
  String notes = 'Bug fixes.',
  String htmlUrl = 'https://github.com/monsiu/Custom-RR/releases/tag/v2.0.0',
  String publishedAt = '2026-01-15T12:00:00Z',
  List<Object?> assets = const <Object?>[],
}) =>
    <String, Object?>{
      'tag_name': tag,
      'name': ?name,
      'body': notes,
      'html_url': htmlUrl,
      'published_at': publishedAt,
      'assets': assets,
    };

http.Response _json(Object body, {int status = 200}) =>
    http.Response(json.encode(body), status);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('UpdateChecker.check', () {
    test('404 returns a no-releases result without throwing', () async {
      _setVersion('1.0.0');
      final checker = _checker((_) async => http.Response('Not Found', 404));
      final result = await checker.check();

      expect(result.isUpdateAvailable, isFalse);
      expect(result.latestVersion, isEmpty);
      expect(result.currentVersion, '1.0.0');
    });

    test('non-200/non-404 throws HttpException', () async {
      _setVersion('1.0.0');
      final checker = _checker((_) async => http.Response('error', 500));
      await expectLater(checker.check(), throwsA(isA<HttpException>()));
    });

    test('HttpException message includes the status code', () async {
      _setVersion('1.0.0');
      final checker = _checker((_) async => http.Response('error', 503));
      await expectLater(
        checker.check(),
        throwsA(isA<HttpException>().having(
          (e) => e.toString(),
          'message',
          contains('503'),
        )),
      );
    });

    test('update available when latest is newer than current', () async {
      _setVersion('1.5.0');
      final checker = _checker((_) async => _json(_release(tag: 'v2.0.0')));
      final result = await checker.check();

      expect(result.isUpdateAvailable, isTrue);
      expect(result.latestVersion, '2.0.0');
      expect(result.currentVersion, '1.5.0');
    });

    test('no update when versions match', () async {
      _setVersion('2.0.0');
      final checker = _checker((_) async => _json(_release(tag: 'v2.0.0')));
      final result = await checker.check();

      expect(result.isUpdateAvailable, isFalse);
    });

    test('no update when latest is older than current', () async {
      _setVersion('2.1.0');
      final checker = _checker((_) async => _json(_release(tag: 'v2.0.0')));
      final result = await checker.check();

      expect(result.isUpdateAvailable, isFalse);
    });

    test('release name falls back to the tag when name field is absent', () async {
      _setVersion('1.0.0');
      final checker = _checker((_) async => _json(_release(tag: 'v2.0.0')));
      final result = await checker.check();

      expect(result.releaseName, 'v2.0.0');
    });

    test('release name falls back to the tag when name field is blank', () async {
      _setVersion('1.0.0');
      final checker = _checker(
        (_) async => _json(_release(tag: 'v2.0.0', name: '   ')),
      );
      final result = await checker.check();

      expect(result.releaseName, 'v2.0.0');
    });

    test('release name uses the provided name when non-empty', () async {
      _setVersion('1.0.0');
      final checker = _checker(
        (_) async => _json(_release(tag: 'v2.0.0', name: 'Version 2.0 - Big Update')),
      );
      final result = await checker.check();

      expect(result.releaseName, 'Version 2.0 - Big Update');
    });

    test('publishedAt is parsed from ISO-8601', () async {
      _setVersion('1.0.0');
      final checker = _checker(
        (_) async => _json(_release(publishedAt: '2026-01-15T12:00:00Z')),
      );
      final result = await checker.check();

      expect(result.publishedAt, DateTime.parse('2026-01-15T12:00:00Z'));
    });

    test('publishedAt is null when the field is absent', () async {
      _setVersion('1.0.0');
      final payload = _release()..remove('published_at');
      final checker = _checker((_) async => _json(payload));
      final result = await checker.check();

      expect(result.publishedAt, isNull);
    });

    test('publishedAt is null when the field is empty', () async {
      _setVersion('1.0.0');
      final payload = Map<String, Object?>.from(_release())
        ..['published_at'] = '';
      final checker = _checker((_) async => _json(payload));
      final result = await checker.check();

      expect(result.publishedAt, isNull);
    });

    test('assets are parsed and URL-validated from the payload', () async {
      _setVersion('1.0.0');
      final checker = _checker((_) async => _json(_release(
        tag: 'v2.0.0',
        assets: <Object?>[
          <String, Object?>{
            'name': 'custom-rr-arm64-v8a.apk',
            'browser_download_url':
                'https://github.com/monsiu/Custom-RR/releases/download/v2.0.0/custom-rr-arm64-v8a.apk',
            'size': 20971520,
            'content_type': 'application/vnd.android.package-archive',
          },
          <String, Object?>{
            'name': 'evil.apk',
            'browser_download_url': 'https://malicious.example.com/evil.apk',
          },
        ],
      )));
      final result = await checker.check();

      expect(result.assets, hasLength(1));
      expect(result.assets.single.name, 'custom-rr-arm64-v8a.apk');
      expect(result.assets.single.sizeBytes, 20971520);
    });

    test('request includes the GitHub API version header', () async {
      _setVersion('1.0.0');
      http.Request? captured;
      final checker = _checker((r) async {
        captured = r;
        return _json(_release());
      });
      await checker.check();

      expect(captured?.headers['X-GitHub-Api-Version'], '2022-11-28');
      expect(captured?.headers['Accept'], 'application/vnd.github+json');
    });
  });
}
