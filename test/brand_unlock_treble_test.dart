import 'package:custom_rr/util/brand_unlock.dart';
import 'package:custom_rr/util/treble_check.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('brandUnlockFor', () {
    test('blocked makers, any casing or spacing', () {
      for (final String m in <String>['HUAWEI', 'Honor', 'vivo', ' iQOO ', 'HONOR']) {
        expect(brandUnlockFor(m)?.policy, UnlockPolicy.blocked, reason: m);
      }
    });

    test('restricted makers', () {
      for (final String m in <String>['OPPO', 'realme', 'Nokia']) {
        expect(brandUnlockFor(m)?.policy, UnlockPolicy.restricted, reason: m);
      }
    });

    test('makers that unlock normally have no rule', () {
      for (final String? m in <String?>[
        'Google', 'samsung', 'Xiaomi', 'OnePlus', 'motorola', 'TECNO', '', null,
      ]) {
        expect(brandUnlockFor(m), isNull, reason: '$m');
      }
    });

    test('every reason is user-facing prose without dashes', () {
      for (final BrandUnlock b in kBrandUnlock.values) {
        expect(b.reason, endsWith('.'));
        expect(b.reason.contains('\u2014') || b.reason.contains('\u2013'), isFalse);
      }
    });
  });

  group('TrebleReport.fromProps', () {
    test('modern A/B arm64 phone with dynamic partitions', () {
      final TrebleReport r = TrebleReport.fromProps(<String, String>{
        'ro.treble.enabled': 'true',
        'ro.product.cpu.abi': 'arm64-v8a',
        'ro.product.cpu.abilist64': 'arm64-v8a',
        'ro.build.ab_update': 'true',
        'ro.boot.slot_suffix': '_a',
        'ro.boot.dynamic_partitions': 'true',
        'ro.vndk.version': '33',
        'ro.product.first_api_level': '31',
      });
      expect(r.treble, isTrue);
      expect(r.arch, GsiArch.arm64);
      expect(r.abSlots, isTrue);
      expect(r.dynamicPartitions, isTrue);
      expect(r.systemAsRoot, isTrue);
      expect(r.imageTag, 'arm64_bvN');
      expect(r.minAndroid, 'Android 13');
      expect(r.headline, 'This phone can run a GSI');
    });

    test('legacy A-only Android 8.1 launch picks the a image', () {
      final TrebleReport r = TrebleReport.fromProps(<String, String>{
        'ro.treble.enabled': 'true',
        'ro.product.cpu.abi': 'arm64-v8a',
        'ro.product.cpu.abilist64': 'arm64-v8a',
        'ro.build.ab_update': '',
        'ro.boot.slot_suffix': '',
        'ro.build.system_root_image': 'false',
        'ro.product.first_api_level': '27',
        'ro.vndk.version': '27',
      });
      expect(r.abSlots, isFalse);
      expect(r.systemAsRoot, isFalse);
      expect(r.imageTag, 'arm64_avN');
      expect(r.minAndroid, 'Android 8.1');
    });

    test('A-only but system-as-root (Android 10 launch) still uses b images', () {
      final TrebleReport r = TrebleReport.fromProps(<String, String>{
        'ro.treble.enabled': 'true',
        'ro.product.cpu.abi': 'arm64-v8a',
        'ro.board.first_api_level': '29',
      });
      expect(r.abSlots, isFalse);
      expect(r.systemAsRoot, isTrue);
      expect(r.imageTag, 'arm64_bvN');
    });

    test('32-bit userspace without a 64-bit ABI list', () {
      final TrebleReport r = TrebleReport.fromProps(<String, String>{
        'ro.treble.enabled': 'true',
        'ro.product.cpu.abi': 'armeabi-v7a',
        'ro.product.cpu.abilist64': '',
        'ro.build.ab_update': 'true',
      });
      expect(r.arch, GsiArch.arm32);
      expect(r.imageTag, 'a64_bvN');
    });

    test('32-bit default ABI on a 64-bit capable phone counts as arm64', () {
      final TrebleReport r = TrebleReport.fromProps(<String, String>{
        'ro.treble.enabled': 'true',
        'ro.product.cpu.abi': 'armeabi-v7a',
        'ro.product.cpu.abilist64': 'arm64-v8a',
      });
      expect(r.arch, GsiArch.arm64);
    });

    test('no Treble means no image recommendation', () {
      final TrebleReport r = TrebleReport.fromProps(<String, String>{
        'ro.treble.enabled': 'false',
        'ro.product.cpu.abi': 'arm64-v8a',
      });
      expect(r.treble, isFalse);
      expect(r.imageTag, isNull);
      expect(r.headline, contains('does not support'));
    });

    test('missing properties never throw', () {
      final TrebleReport r = TrebleReport.fromProps(const <String, String>{});
      expect(r.treble, isFalse);
      expect(r.arch, GsiArch.unknown);
      expect(r.vendorSdk, isNull);
      expect(r.minAndroid, isNull);
    });

    test('non-numeric vndk version falls back to the vendor SDK', () {
      final TrebleReport r = TrebleReport.fromProps(<String, String>{
        'ro.treble.enabled': 'true',
        'ro.product.cpu.abi': 'arm64-v8a',
        'ro.vndk.version': 'VanillaIceCream',
        'ro.vendor.build.version.sdk': '35',
      });
      expect(r.minAndroid, 'Android 15');
    });

    test('x86_64 emulator', () {
      final TrebleReport r = TrebleReport.fromProps(<String, String>{
        'ro.treble.enabled': 'true',
        'ro.product.cpu.abi': 'x86_64',
        'ro.build.ab_update': 'true',
      });
      expect(r.arch, GsiArch.x86_64);
      expect(r.imageTag, 'x86_64_bvN');
      expect(r.headline, contains('x86_64'));
    });
  });

  test('androidVersionForSdk', () {
    expect(androidVersionForSdk(28), 'Android 9');
    expect(androidVersionForSdk(32), 'Android 12L');
    expect(androidVersionForSdk(36), 'Android 16');
    expect(androidVersionForSdk(99), 'API 99');
  });
}
