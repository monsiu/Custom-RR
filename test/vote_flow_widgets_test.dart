import 'dart:io';

import 'package:custom_rr/data/catalog_repository.dart';
import 'package:custom_rr/data/most_wanted_repository.dart';
import 'package:custom_rr/data/watched_devices_repository.dart';
import 'package:custom_rr/theme.dart';
import 'package:custom_rr/util/bootloader_lock.dart';
import 'package:custom_rr/util/brand_unlock.dart';
import 'package:custom_rr/util/device_detector.dart';
import 'package:custom_rr/util/treble_check.dart';
import 'package:custom_rr/widgets/bootloader_lock_banner.dart';
import 'package:custom_rr/widgets/brand_unlock_banner.dart';
import 'package:custom_rr/widgets/device_request_sheet.dart';
import 'package:custom_rr/widgets/device_suggestion.dart';
import 'package:custom_rr/widgets/treble_check_card.dart';
import 'package:custom_rr/widgets/watched_device_banner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final String catalog = File('assets/catalog.json').readAsStringSync();
    await CatalogRepository.instance.load(overrideJson: catalog);
    MostWantedRepository.instance.apply(
      '{"total": 268, "devices": {"fogona": {"rank": 7, "votes": 3}}}',
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    WatchedDevicesRepository.instance.debugReset();
    await WatchedDevicesRepository.instance.load();
  });

  void bigView(WidgetTester tester) {
    tester.view.physicalSize = const Size(500, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('DeviceRequestSheet', () {
    Widget sheet({
      BootloaderLock? lock,
      BrandUnlock? brandUnlock,
      String codename = 'fogona',
      VoidCallback? onRequest,
    }) => _wrap(
      DeviceRequestSheet(
        name: 'motorola moto g play - 2024',
        codename: codename,
        lock: lock,
        brandUnlock: brandUnlock,
        onRequest: onRequest ?? () {},
        onTreble: () {},
        onXda: () {},
        onCommunity: () {},
        onMostWanted: () {},
      ),
    );

    testWidgets('uncovered phone: answer first, then vote', (WidgetTester tester) async {
      bigView(tester);
      int requested = 0;
      await tester.pumpWidget(sheet(onRequest: () => requested++));
      expect(find.text('No builds for motorola moto g play - 2024 yet'), findsOneWidget);
      expect(find.textContaining('does not make a build happen'), findsOneWidget);
      expect(find.text('Treble & GSI'), findsOneWidget);
      expect(find.text('Search XDA'), findsOneWidget);
      expect(find.text('Community builds'), findsOneWidget);
      expect(find.text('#7 of 268 on the most-wanted list, 3 votes so far.'), findsOneWidget);
      expect(find.text('Tell me when it is added'), findsOneWidget);
      expect(find.text('See most-wanted list'), findsOneWidget);
      await tester.tap(find.text('Add my vote'));
      await tester.pumpAndSettle();
      expect(requested, 1);
    });

    testWidgets('no vote count when the phone is not ranked', (WidgetTester tester) async {
      bigView(tester);
      await tester.pumpWidget(sheet(codename: 'notranked'));
      expect(find.textContaining('most-wanted list,'), findsNothing);
    });

    testWidgets('watch toggle persists the phone', (WidgetTester tester) async {
      bigView(tester);
      await tester.pumpWidget(sheet());
      await tester.tap(find.text('Tell me when it is added'));
      await tester.pumpAndSettle();
      expect(WatchedDevicesRepository.instance.isWatched('fogona'), isTrue);
      await tester.tap(find.text('Tell me when it is added'));
      await tester.pumpAndSettle();
      expect(WatchedDevicesRepository.instance.isWatched('fogona'), isFalse);
    });

    testWidgets('carrier-locked model: explains, no vote', (WidgetTester tester) async {
      bigView(tester);
      await tester.pumpWidget(sheet(lock: const BootloaderLock(model: 'SM-A015U', region: 'US')));
      expect(find.text('This phone cannot be flashed'), findsOneWidget);
      expect(find.textContaining('SM-A015U'), findsOneWidget);
      expect(find.text('Add my vote'), findsNothing);
      expect(find.text('Tell me when it is added'), findsNothing);
      expect(find.text('Got it'), findsOneWidget);
    });

    testWidgets('blocked brand: explains, no vote', (WidgetTester tester) async {
      bigView(tester);
      await tester.pumpWidget(sheet(brandUnlock: brandUnlockFor('vivo')));
      expect(find.text('This phone cannot be flashed'), findsOneWidget);
      expect(find.textContaining('vivo does not offer'), findsOneWidget);
      expect(find.text('Add my vote'), findsNothing);
    });

    testWidgets('restricted brand: caution, vote still offered', (WidgetTester tester) async {
      bigView(tester);
      await tester.pumpWidget(sheet(brandUnlock: brandUnlockFor('realme')));
      expect(find.textContaining('Deep Testing'), findsOneWidget);
      expect(find.text('Add my vote'), findsOneWidget);
    });
  });

  group('DeviceSuggestion warnings', () {
    Future<void> pumpDevice(WidgetTester tester, DetectedDevice d) async {
      bigView(tester);
      await tester.pumpWidget(_wrap(DeviceSuggestion(debugDevice: d)));
      await tester.pumpAndSettle();
    }

    testWidgets('uncovered vivo phone gets the brand banner', (WidgetTester tester) async {
      await pumpDevice(
        tester,
        const DetectedDevice(codename: 'notarealcn1', manufacturer: 'vivo', model: 'V2250'),
      );
      expect(find.byType(BrandUnlockBanner), findsOneWidget);
      expect(find.text('Bootloader cannot normally be unlocked'), findsOneWidget);
    });

    testWidgets('uncovered realme phone gets the amber note', (WidgetTester tester) async {
      await pumpDevice(
        tester,
        const DetectedDevice(codename: 'notarealcn2', manufacturer: 'realme', model: 'RMX3630'),
      );
      expect(find.text('Bootloader unlocking is restricted'), findsOneWidget);
    });

    testWidgets('US Samsung model shows the model banner, not the brand one',
        (WidgetTester tester) async {
      await pumpDevice(
        tester,
        const DetectedDevice(codename: 'notarealcn3', manufacturer: 'samsung', model: 'SM-A015U'),
      );
      expect(find.byType(BootloaderLockBanner), findsOneWidget);
      expect(find.byType(BrandUnlockBanner), findsNothing);
    });

    testWidgets('a catalogued phone gets no brand warning', (WidgetTester tester) async {
      await pumpDevice(
        tester,
        const DetectedDevice(codename: 'oriole', manufacturer: 'Google', model: 'Pixel 6'),
      );
      expect(find.byType(BrandUnlockBanner), findsNothing);
      expect(find.textContaining('tap to see ROMs'), findsOneWidget);
    });

    testWidgets('the vote button opens the in-app answer', (WidgetTester tester) async {
      await pumpDevice(
        tester,
        const DetectedDevice(codename: 'fogona', manufacturer: 'motorola', model: 'moto g play - 2024'),
      );
      expect(find.text("Your phone (fogona) isn't in the catalog yet"), findsOneWidget);
      expect(find.text('#7 of 268 on the most-wanted list, 3 votes so far.'), findsOneWidget);
      await tester.tap(find.text('Add my vote'));
      await tester.pumpAndSettle();
      expect(find.byType(DeviceRequestSheet), findsOneWidget);
      expect(find.text('No builds for motorola moto g play - 2024 yet'), findsOneWidget);
    });

    testWidgets('compact home card shows the rank in its subtitle', (WidgetTester tester) async {
      bigView(tester);
      await tester.pumpWidget(_wrap(const DeviceSuggestion(
        compact: true,
        debugDevice: DetectedDevice(
          codename: 'fogona',
          manufacturer: 'motorola',
          model: 'moto g play - 2024',
        ),
      )));
      await tester.pumpAndSettle();
      expect(find.text('Not listed · #7 most wanted'), findsOneWidget);
      await tester.tap(find.text('Your phone (fogona)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add my vote'));
      await tester.pumpAndSettle();
      expect(find.byType(DeviceRequestSheet), findsOneWidget);
    });
  });

  group('WatchedDeviceBanner', () {
    testWidgets('appears once a watched phone is in the catalog, dismiss clears it',
        (WidgetTester tester) async {
      bigView(tester);
      await WatchedDevicesRepository.instance.watch('oriole', 'Pixel 6');
      await WatchedDevicesRepository.instance.watch('fogona', 'moto g play 2024');
      await tester.pumpWidget(_wrap(const WatchedDeviceBanner()));
      expect(find.text('Good news: Pixel 6 is now in the catalog'), findsOneWidget);
      expect(find.textContaining('moto g play 2024'), findsNothing);
      await tester.tap(find.byTooltip('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Good news'), findsNothing);
      expect(WatchedDevicesRepository.instance.isWatched('oriole'), isFalse);
      expect(WatchedDevicesRepository.instance.isWatched('fogona'), isTrue);
    });

    testWidgets('renders nothing when no watched phone is covered', (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(const WatchedDeviceBanner()));
      expect(find.textContaining('Good news'), findsNothing);
    });
  });

  group('TrebleCheckCard', () {
    testWidgets('shows the image tag and details', (WidgetTester tester) async {
      bigView(tester);
      await tester.pumpWidget(_wrap(TrebleCheckCard(
        debugReport: TrebleReport.fromProps(<String, String>{
          'ro.treble.enabled': 'true',
          'ro.product.cpu.abi': 'arm64-v8a',
          'ro.build.ab_update': 'true',
          'ro.boot.dynamic_partitions': 'true',
          'ro.vndk.version': '34',
        }),
      )));
      expect(find.text('This phone can run a GSI'), findsOneWidget);
      expect(find.text('arm64_bvN'), findsOneWidget);
      expect(find.text('A/B (two slots)'), findsOneWidget);
      expect(find.text('Yes, flash from fastbootd'), findsOneWidget);
      expect(find.text('Android 14 or newer'), findsOneWidget);
    });

    testWidgets('explains when Treble is missing', (WidgetTester tester) async {
      bigView(tester);
      await tester.pumpWidget(_wrap(TrebleCheckCard(
        debugReport: TrebleReport.fromProps(const <String, String>{'ro.treble.enabled': 'false'}),
      )));
      expect(find.textContaining('does not support Project Treble'), findsOneWidget);
      expect(find.textContaining('device-specific ROM'), findsOneWidget);
    });

    testWidgets('renders nothing off Android', (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(const TrebleCheckCard()));
      await tester.pump();
      expect(find.byType(Card), findsNothing);
    });
  });
}
