import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/catalog_repository.dart';
import 'data/freshness_repository.dart';
import 'data/most_wanted_repository.dart';
import 'data/selected_device_controller.dart';
import 'data/update_notifier.dart';
import 'data/watched_devices_repository.dart';
import 'data/wishlist_repository.dart';
import 'theme_controller.dart';
import 'util/platform_shell.dart';
import 'widgets/donation_nudge.dart';
import 'widgets/rating_nudge.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  initPlatformShell();
  // Desktop has plenty of RAM and grids scroll through many images;
  // raise the image cache so we don't re-decode on scroll-back.
  if (useDesktopShell) {
    PaintingBinding.instance.imageCache
      ..maximumSize = 2000
      ..maximumSizeBytes = 400 * 1024 * 1024;
  }
  // Fire and forget: these platform-channel calls don't need to gate
  // first paint, and awaiting them extends the native splash by a frame
  // or two each. The visual difference if portrait lock lands one frame
  // late is imperceptible.
  unawaited(
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]),
  );
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  // Critical-path: things the first frame actually reads.
  // Freshness + wishlist are wired through ChangeNotifier, so we kick
  // their loads here but do NOT await them; pages rebuild via listeners
  // once the data lands. This shaves cold-start time on Linux/desktop.
  unawaited(FreshnessRepository.instance.load());
  unawaited(WishlistRepository.instance.load());
  unawaited(WatchedDevicesRepository.instance.load());
  unawaited(MostWantedRepository.instance.load());
  unawaited(SelectedDeviceController.instance.load());
  unawaited(DonationNudge.registerLaunch());
  unawaited(DonationNudge.loadHiddenState());
  unawaited(RatingNudge.registerLaunch());
  UpdateNotifier.instance.start();
  await Future.wait<void>(<Future<void>>[
    ThemeController.instance.load(),
    CatalogRepository.instance.load(),
  ]);
  runApp(const CustomRrApp());
}
