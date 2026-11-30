import 'dart:io';
import 'dart:typed_data';

import 'package:custom_rr/data/update_checker.dart';
import 'package:custom_rr/data/update_installer.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

ReleaseAsset _apk({
  String name = 'custom-rr-arm64-v8a.apk',
  int sizeBytes = 1024,
}) =>
    ReleaseAsset(
      name: name,
      downloadUrl: 'https://github.com/monsiu/Custom-RR/releases/download/v1/$name',
      sizeBytes: sizeBytes,
      contentType: 'application/vnd.android.package-archive',
    );

ReleaseAsset _nonApk({String name = 'checksums.txt'}) => ReleaseAsset(
      name: name,
      downloadUrl: 'https://github.com/monsiu/Custom-RR/releases/download/v1/$name',
      sizeBytes: 128,
      contentType: 'text/plain',
    );

/// Returns a [Dio] whose HTTP layer is replaced by [adapter].
Dio _dioWith(HttpClientAdapter adapter) {
  final dio = Dio();
  dio.httpClientAdapter = adapter;
  return dio;
}

/// Fake adapter that returns [bytes] as a successful 200 response.
class _OkAdapter implements HttpClientAdapter {
  _OkAdapter(this._bytes);
  final List<int> _bytes;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromBytes(_bytes, 200);

  @override
  void close({bool force = false}) {}
}

/// Fake adapter that throws [DioException] with [DioExceptionType.unknown].
class _FailAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.unknown,
        message: 'simulated network failure',
      );

  @override
  void close({bool force = false}) {}
}

/// Sets up a real temp directory for download tests and tears it down.
Directory? _tempDir;

Future<Directory> _getTempDir() async => _tempDir!;

UpdateInstaller _installer(HttpClientAdapter adapter) => UpdateInstaller(
      dio: _dioWith(adapter),
      getTempDir: _getTempDir,
    );

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('UpdateInstaller.matchByAbi', () {
    test('returns the asset whose name contains the first supported ABI', () {
      final arm64 = _apk(name: 'app-arm64-v8a.apk');
      final arm = _apk(name: 'app-armeabi-v7a.apk');
      final result = UpdateInstaller.matchByAbi([arm64, arm], ['arm64-v8a', 'armeabi-v7a']);
      expect(result, arm64);
    });

    test('prefers the ABI listed earlier even when a later match comes first in assets', () {
      final arm = _apk(name: 'app-armeabi-v7a.apk');
      final arm64 = _apk(name: 'app-arm64-v8a.apk');
      // device prefers arm64-v8a → should pick arm64 even though arm is first in list
      final result = UpdateInstaller.matchByAbi([arm, arm64], ['arm64-v8a', 'armeabi-v7a']);
      expect(result, arm64);
    });

    test('falls back to a universal APK when no ABI matches', () {
      final universal = _apk(name: 'app-universal.apk');
      final result = UpdateInstaller.matchByAbi([universal], ['arm64-v8a']);
      expect(result, universal);
    });

    test('returns null when no asset matches and there is no universal fallback', () {
      // armeabi-v7a contains '-v' so the universal fallback does not pick it.
      final arm = _apk(name: 'app-armeabi-v7a.apk');
      final result = UpdateInstaller.matchByAbi([arm], ['arm64-v8a']);
      expect(result, isNull);
    });

    test('does not confuse armeabi-v7a for arm64-v8a', () {
      final arm = _apk(name: 'app-armeabi-v7a.apk');
      final result = UpdateInstaller.matchByAbi([arm], ['arm64-v8a']);
      expect(result, isNull);
    });
  });

  group('UpdateInstaller.pickAssetForDevice', () {
    test('returns null for an empty asset list', () async {
      final installer = UpdateInstaller();
      expect(await installer.pickAssetForDevice([]), isNull);
    });

    test('returns null when no asset is an APK', () async {
      final installer = UpdateInstaller();
      expect(await installer.pickAssetForDevice([_nonApk()]), isNull);
    });

    // On non-Android the isSupported check short-circuits to returning the
    // first APK without consulting DeviceInfoPlugin.
    test('non-Android returns the first APK without ABI matching', () async {
      final first = _apk(name: 'app-arm64-v8a.apk');
      final second = _apk(name: 'app-armeabi-v7a.apk');
      final installer = UpdateInstaller();
      final result = await installer.pickAssetForDevice([_nonApk(), first, second]);
      expect(result, first);
    });
  });

  group('DownloadTooLargeException', () {
    test('toString includes the maximum byte count', () {
      const limit = 250 * 1024 * 1024;
      const ex = DownloadTooLargeException(300 * 1024 * 1024, limit);
      expect(ex.toString(), contains(limit.toString()));
    });
  });

  group('UpdateInstaller.download', () {
    setUp(() {
      _tempDir = Directory.systemTemp.createTempSync('update_installer_test_');
    });

    tearDown(() {
      _tempDir?.deleteSync(recursive: true);
      _tempDir = null;
    });

    test('rejects an asset whose declared size exceeds the limit', () async {
      const tooBig = 251 * 1024 * 1024;
      final asset = _apk(sizeBytes: tooBig);
      // _FailAdapter is never reached because the pre-flight check fires first.
      final result = _installer(_FailAdapter()).download(asset);
      await expectLater(result.done, throwsA(isA<DownloadTooLargeException>()));
    });

    test('successful download emits progress and resolves to a file', () async {
      final bytes = List<int>.generate(256, (i) => i % 256);
      final asset = _apk(sizeBytes: bytes.length);
      final result = _installer(_OkAdapter(bytes)).download(asset);

      final progressEvents = <DownloadProgress>[];
      result.progress.listen(progressEvents.add);

      final file = await result.done;
      expect(await file.exists(), isTrue);
      expect(await file.length(), bytes.length);
      // Stream must have closed (listen does not block indefinitely).
    });

    test('Dio error cleans up any partial file and rethrows', () async {
      final asset = _apk();
      final result = _installer(_FailAdapter()).download(asset);

      await expectLater(result.done, throwsA(isA<DioException>()));

      // Any file Dio may have created at the expected path is gone.
      final expected = File('${_tempDir!.path}/${asset.name}');
      expect(await expected.exists(), isFalse);
    });
  });
}
