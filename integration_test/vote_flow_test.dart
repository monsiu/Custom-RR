// On-device checks for the 1.6.0 request flow. Run on an Android device or
// emulator: flutter test integration_test/vote_flow_test.dart -d <device>
import 'dart:io';

import 'package:custom_rr/data/catalog_repository.dart';
import 'package:custom_rr/data/most_wanted_repository.dart';
import 'package:custom_rr/data/watched_devices_repository.dart';
import 'package:custom_rr/theme.dart';
import 'package:custom_rr/util/bootloader_lock.dart';
import 'package:custom_rr/util/device_detector.dart';
import 'package:custom_rr/util/treble_check.dart';
import 'package:custom_rr/widgets/device_request_sheet.dart';
import 'package:custom_rr/widgets/device_suggestion.dart';
import 'package:custom_rr/widgets/treble_check_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await CatalogRepository.instance.load();
    await WatchedDevicesRepository.instance.load();
  });

  testWidgets('the Treble channel reads real build properties', (WidgetTester tester) async {
    expect(Platform.isAndroid, isTrue);
    final TrebleReport? r = await TrebleCheck.read();
    expect(r, isNotNull, reason: 'MethodChannel custom_rr/treble returned nothing');
    // Every emulator image since API 28 is Treble.
    expect(r!.treble, isTrue);
    expect(r.arch, isNot(GsiArch.unknown));
    expect(r.vendorSdk, isNotNull);
    expect(r.imageTag, isNotNull);
    // ignore: avoid_print
    print('TREBLE ${r.arch} ab=${r.abSlots} sar=${r.systemAsRoot} '
        'dyn=${r.dynamicPartitions} vendor=${r.vendorSdk} tag=${r.imageTag}');

    await tester.pumpWidget(_wrap(const TrebleCheckCard()));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text(r.imageTag!), findsOneWidget);
  });

  testWidgets('detected phone: card, vote sheet, and watch toggle', (WidgetTester tester) async {
    final DetectedDevice device = await DeviceDetector.instance.detect();
    expect(device.hasCodename, isTrue);
    final bool covered =
        CatalogRepository.instance.deviceRefByCodenameOnly(device.codename) != null;
    final bool locked = bootloaderLockForModel(device.model) != null;
    // ignore: avoid_print
    print('DEVICE ${device.manufacturer} ${device.model} (${device.codename}) '
        'covered=$covered locked=$locked');

    await tester.pumpWidget(_wrap(const DeviceSuggestion()));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    if (covered) {
      expect(find.textContaining('tap to see ROMs'), findsOneWidget);
      return;
    }
    expect(find.text("Your phone (${device.codename}) isn't in the catalog yet"), findsOneWidget);
    await tester.tap(find.text('Add my vote'));
    await tester.pumpAndSettle();
    expect(find.byType(DeviceRequestSheet), findsOneWidget);
    if (locked) {
      expect(find.text('This phone cannot be flashed'), findsOneWidget);
      return;
    }
    expect(find.textContaining('does not make a build happen'), findsOneWidget);

    await WatchedDevicesRepository.instance.unwatch(device.codename);
    await tester.tap(find.text('Tell me when it is added'));
    await tester.pumpAndSettle();
    expect(WatchedDevicesRepository.instance.isWatched(device.codename), isTrue);
    await WatchedDevicesRepository.instance.unwatch(device.codename);
  });

  testWidgets('most-wanted fetch never breaks the app', (WidgetTester tester) async {
    await MostWantedRepository.instance.load();
    // Before the first weekly publish the file may not exist; either way no throw.
    expect(MostWantedRepository.instance.total, greaterThanOrEqualTo(0));
  });
}
