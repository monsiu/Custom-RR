import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What a phone's build properties say about running a GSI, and which image
/// to pick. Built from plain `getprop` values so it can be unit-tested.
@immutable
class TrebleReport {
  const TrebleReport({
    required this.treble,
    required this.arch,
    required this.abSlots,
    required this.dynamicPartitions,
    required this.systemAsRoot,
    required this.vendorSdk,
  });

  /// Reads the report out of `getprop` values keyed by property name.
  factory TrebleReport.fromProps(Map<String, String> p) {
    String v(String key) => (p[key] ?? '').trim().toLowerCase();
    int? n(String key) => int.tryParse(v(key));

    final String abi = v('ro.product.cpu.abi');
    final bool has64 = v('ro.product.cpu.abilist64').isNotEmpty;
    final GsiArch arch = abi.startsWith('arm64')
        ? GsiArch.arm64
        : abi.startsWith('x86_64')
        ? GsiArch.x86_64
        : abi.startsWith('armeabi') && has64
        ? GsiArch.arm64
        : abi.startsWith('armeabi')
        ? GsiArch.arm32
        : GsiArch.unknown;

    final bool ab = v('ro.build.ab_update') == 'true' ||
        v('ro.boot.slot_suffix').isNotEmpty;
    final bool dynamic = v('ro.boot.dynamic_partitions') == 'true';
    final int? firstApi =
        n('ro.board.first_api_level') ?? n('ro.product.first_api_level');
    // Android 10+ launches are system-as-root by definition.
    final bool sar = v('ro.build.system_root_image') == 'true' ||
        ab ||
        (firstApi != null && firstApi >= 29);
    final int? vendorSdk = n('ro.vndk.version') ??
        n('ro.vendor.build.version.sdk') ??
        n('ro.build.version.sdk');

    return TrebleReport(
      treble: v('ro.treble.enabled') == 'true',
      arch: arch,
      abSlots: ab,
      dynamicPartitions: dynamic,
      systemAsRoot: sar,
      vendorSdk: vendorSdk,
    );
  }

  final bool treble;
  final GsiArch arch;
  final bool abSlots;
  final bool dynamicPartitions;
  final bool systemAsRoot;

  /// API level the vendor partition targets; a GSI must be this version or
  /// newer.
  final int? vendorSdk;

  /// GSI file-name tag projects use, e.g. `arm64_bvN` (b = system-as-root).
  String? get imageTag {
    if (!treble || arch == GsiArch.unknown) return null;
    final String a = switch (arch) {
      GsiArch.arm64 => 'arm64',
      GsiArch.arm32 => 'a64',
      GsiArch.x86_64 => 'x86_64',
      GsiArch.unknown => '',
    };
    return '${a}_${systemAsRoot ? 'b' : 'a'}vN';
  }

  /// Minimum Android version for the GSI, e.g. `Android 13`.
  String? get minAndroid =>
      vendorSdk == null ? null : androidVersionForSdk(vendorSdk!);

  /// One-line summary for the top of the result card.
  String get headline {
    if (!treble) return 'This phone does not support Project Treble';
    if (arch == GsiArch.x86_64) return 'Treble supported (x86_64, emulator or PC)';
    return 'This phone can run a GSI';
  }
}

enum GsiArch { arm64, arm32, x86_64, unknown }

/// `Android 14` for API 34. Falls back to `API <n>` for unknown levels.
String androidVersionForSdk(int sdk) {
  const Map<int, String> names = <int, String>{
    26: '8.0', 27: '8.1', 28: '9', 29: '10', 30: '11', 31: '12', 32: '12L',
    33: '13', 34: '14', 35: '15', 36: '16', 37: '17',
  };
  final String? name = names[sdk];
  return name == null ? 'API $sdk' : 'Android $name';
}

/// Reads the properties through the `custom_rr/treble` channel in
/// MainActivity. Android only; returns null anywhere else or on failure.
class TrebleCheck {
  static const MethodChannel _channel = MethodChannel('custom_rr/treble');

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  static Future<TrebleReport?> read() async {
    if (!isSupported) return null;
    try {
      final Map<Object?, Object?>? raw =
          await _channel.invokeMethod<Map<Object?, Object?>>('props');
      if (raw == null) return null;
      return TrebleReport.fromProps(<String, String>{
        for (final MapEntry<Object?, Object?> e in raw.entries)
          '${e.key}': '${e.value ?? ''}',
      });
    } on Object {
      return null;
    }
  }
}
