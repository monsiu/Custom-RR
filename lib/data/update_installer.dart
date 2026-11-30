import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../util/build_flags.dart';
import 'update_checker.dart';

/// Snapshot of a download in flight. Emitted by [UpdateInstaller.download]
/// so the UI can render a progress bar.
class DownloadProgress {
  const DownloadProgress(this.received, this.total);

  /// Bytes received so far.
  final int received;

  /// Total bytes if known. -1 when the server did not report a length.
  final int total;

  bool get isIndeterminate => total <= 0;
  double? get fraction =>
      isIndeterminate ? null : (received / total).clamp(0.0, 1.0);
}

/// Thrown when none of the release assets match this device's ABIs.
class NoMatchingApkException implements Exception {
  NoMatchingApkException(this.supportedAbis, this.assetNames);
  final List<String> supportedAbis;
  final List<String> assetNames;
  @override
  String toString() =>
      'No APK in release matches device ABIs $supportedAbis '
      '(available: $assetNames)';
}

/// Thrown when the system installer refuses to launch the APK.
class InstallLaunchException implements Exception {
  InstallLaunchException(this.message);
  final String message;
  @override
  String toString() => 'Installer failed: $message';
}

/// Downloads the per-ABI APK that matches the current Android device from a
/// GitHub release and hands it to the system package installer. Android-only;
/// callers should gate UI on [isSupported].
class UpdateInstaller {
  static const int _maxApkBytes = 250 * 1024 * 1024;
  UpdateInstaller({
    DeviceInfoPlugin? deviceInfo,
    Dio? dio,
    @visibleForTesting Future<Directory> Function()? getTempDir,
  })  : _deviceInfo = deviceInfo ?? DeviceInfoPlugin(),
        _dio = dio ?? Dio(),
        _getTempDir = getTempDir ?? getTemporaryDirectory;

  static final UpdateInstaller instance = UpdateInstaller();

  final DeviceInfoPlugin _deviceInfo;
  final Dio _dio;
  final Future<Directory> Function() _getTempDir;

  /// True on Android (the only platform where APK side-loading makes sense).
  /// Always false in F-Droid and Play builds: those variants ship without the
  /// in-app installer because the store updates the app itself.
  static bool get isSupported =>
      kSelfUpdateEnabled && !kIsWeb && Platform.isAndroid;

  /// Picks the best-matching APK asset for this device, preferring earlier
  /// entries in [AndroidDeviceInfo.supportedAbis] (which Android orders by
  /// preference). Returns `null` if there are no APKs at all.
  Future<ReleaseAsset?> pickAssetForDevice(List<ReleaseAsset> assets) async {
    final List<ReleaseAsset> apks =
        assets.where((ReleaseAsset a) => a.isApk).toList();
    if (apks.isEmpty) return null;
    if (!isSupported) return apks.first;

    final AndroidDeviceInfo info = await _deviceInfo.androidInfo;
    final List<String> abis = info.supportedAbis;
    final ReleaseAsset? match = matchByAbi(apks, abis);
    if (match == null) {
      throw NoMatchingApkException(
        abis,
        apks.map((ReleaseAsset a) => a.name).toList(growable: false),
      );
    }
    return match;
  }

  /// Picks the best asset from [apks] for the given [abis] (ordered by
  /// preference), or null if no ABI match and no universal APK exists.
  @visibleForTesting
  static ReleaseAsset? matchByAbi(List<ReleaseAsset> apks, List<String> abis) {
    for (final String abi in abis) {
      // Match on `-<abi>-` or `-<abi>.apk` so we do not accidentally pick
      // `armeabi-v7a` when looking for `arm`.
      for (final ReleaseAsset asset in apks) {
        final String lower = asset.name.toLowerCase();
        if (lower.contains('-$abi-') || lower.contains('-$abi.')) {
          return asset;
        }
      }
    }
    // No ABI match. Fall back to a "universal" APK if one was uploaded.
    for (final ReleaseAsset asset in apks) {
      final String lower = asset.name.toLowerCase();
      if (lower.contains('universal') || !lower.contains('-v')) {
        return asset;
      }
    }
    return null;
  }

  /// Downloads [asset] into the app's temporary directory and emits
  /// progress events on the returned stream. The stream completes when
  /// the file is fully written; the future returned by [done] resolves to
  /// the local file path.
  ///
  /// Pass [cancelToken] to abort an in-flight download.
  ({Stream<DownloadProgress> progress, Future<File> done}) download(
    ReleaseAsset asset, {
    CancelToken? cancelToken,
  }) {
    final StreamController<DownloadProgress> controller =
        StreamController<DownloadProgress>.broadcast();
    final Future<File> file = _runDownload(asset, controller, cancelToken);
    return (progress: controller.stream, done: file);
  }

  Future<File> _runDownload(
    ReleaseAsset asset,
    StreamController<DownloadProgress> controller,
    CancelToken? cancelToken,
  ) async {
    File? partialFile;
    final CancelToken downloadToken = CancelToken();
    cancelToken?.whenCancel.then((DioException error) {
      downloadToken.cancel(error);
    });
    try {
      if (asset.sizeBytes > _maxApkBytes) {
        throw DownloadTooLargeException(asset.sizeBytes, _maxApkBytes);
      }
      final Directory dir = await _getTempDir();
      final String safeName = asset.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final File file = File('${dir.path}/$safeName');
      partialFile = file;
      if (await file.exists()) {
        await file.delete();
      }
      await _dio.download(
        asset.downloadUrl,
        file.path,
        cancelToken: downloadToken,
        options: Options(
          followRedirects: true,
          receiveDataWhenStatusError: false,
          // Enforced while streaming, including when the API omitted size.
          // APKs for this app are far smaller than this ceiling.
          receiveTimeout: const Duration(minutes: 5),
          headers: <String, String>{
            'Accept': 'application/octet-stream',
          },
        ),
        onReceiveProgress: (int received, int total) {
          if (received > _maxApkBytes) {
            downloadToken.cancel('APK exceeds download size limit');
          }
          if (!controller.isClosed) {
            controller.add(DownloadProgress(received, total));
          }
        },
      );
      final int downloadedBytes = await file.length();
      if (downloadedBytes > _maxApkBytes) {
        await file.delete();
        throw DownloadTooLargeException(downloadedBytes, _maxApkBytes);
      }
      return file;
    } catch (_) {
      final File? file = partialFile;
      if (file != null && await file.exists()) {
        await file.delete();
      }
      rethrow;
    } finally {
      await controller.close();
    }
  }

  /// Launches the system package installer for [apk]. The user still has
  /// to confirm in Android's installer UI. Throws [InstallLaunchException]
  /// if the OS refuses (most commonly because "Install unknown apps" is
  /// disabled for this app).
  Future<void> install(File apk) async {
    final OpenResult result = await OpenFilex.open(
      apk.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      throw InstallLaunchException(result.message);
    }
  }
}

class DownloadTooLargeException implements Exception {
  const DownloadTooLargeException(this.actualBytes, this.maximumBytes);
  final int actualBytes;
  final int maximumBytes;
  @override
  String toString() => 'APK exceeds maximum size of $maximumBytes bytes';
}
