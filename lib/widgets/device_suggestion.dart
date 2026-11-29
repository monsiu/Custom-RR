import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/catalog_repository.dart';
import '../data/most_wanted_repository.dart';
import '../models.dart';
import '../routes.dart';
import '../theme.dart';
import '../util/bootloader_lock.dart';
import '../util/brand_unlock.dart';
import '../util/device_detector.dart';
import '../util/xda_search.dart';
import '../widgets/bootloader_lock_banner.dart';
import '../widgets/catalog_card.dart' show xdaSearchUri;
import 'brand_unlock_banner.dart';
import 'device_request_sheet.dart';

void _askForDevice(BuildContext context, DetectedDevice device) {
  showDeviceRequestSheet(
    context,
    name: '${device.manufacturer} ${device.model}'.trim(),
    brand: device.manufacturer,
    model: device.model,
    codename: device.codename,
    lock: bootloaderLockForModel(device.model),
  );
}

/// On-device suggestion shown at the top of the Home and Find My Phone pages.
///
/// On Android it detects the phone's codename and, when the catalog lists it,
/// offers a one-tap jump to that device's page. When the phone is not in the
/// catalog it nudges toward Treble/GSI and the device-request flow instead.
/// Renders nothing on iOS, desktop, web, or while detection is in flight, so
/// callers can drop it in unconditionally.
class DeviceSuggestion extends StatefulWidget {
  const DeviceSuggestion({super.key, this.compact = false, this.debugDevice});

  /// Shows the unmatched-device suggestion as a short expandable row.
  /// Home uses this to keep the catalog and primary actions in view.
  final bool compact;

  /// Skips on-device detection; tests only.
  @visibleForTesting
  final DetectedDevice? debugDevice;

  @override
  State<DeviceSuggestion> createState() => _DeviceSuggestionState();
}

class _DeviceSuggestionState extends State<DeviceSuggestion> {
  DetectedDevice? _device;
  DeviceRef? _match;
  DeviceEntry? _brandEntry;
  BootloaderLock? _lock;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _detect();
  }

  Future<void> _detect() async {
    final DetectedDevice device;
    if (widget.debugDevice != null) {
      device = widget.debugDevice!;
    } else {
      if (!DeviceDetector.isSupported) return;
      device = await DeviceDetector.instance.detect();
    }
    if (!mounted || !device.hasCodename) return;
    final CatalogRepository repo = CatalogRepository.instance;
    final DeviceRef? ref = repo.deviceRefByCodenameOnly(device.codename);
    DeviceEntry? brandEntry;
    if (ref != null) {
      for (final DeviceEntry d in repo.devices) {
        if (d.name == ref.brand) {
          brandEntry = d;
          break;
        }
      }
    }
    setState(() {
      _device = device;
      _match = ref;
      _brandEntry = brandEntry;
      _lock = bootloaderLockForModel(device.model);
    });
  }

  void _openDevicePage() {
    final DeviceRef? ref = _match;
    final DeviceEntry? brand = _brandEntry;
    if (ref == null || brand == null) return;
    context.push(AppRoutes.deviceModelDetail(brand.slug, ref.codename));
  }

  @override
  Widget build(BuildContext context) {
    final DetectedDevice? device = _device;
    if (_dismissed || device == null || !device.hasCodename) {
      return const SizedBox.shrink();
    }
    final Widget card = _match != null && _brandEntry != null
        ? _MatchedCard(
            device: device,
            match: _match!,
            onView: _openDevicePage,
            onDismiss: () => setState(() => _dismissed = true),
          )
        : widget.compact
        ? _CompactUnmatchedCard(
            device: device,
            onDismiss: () => setState(() => _dismissed = true),
          )
        : _UnmatchedCard(
            device: device,
            onDismiss: () => setState(() => _dismissed = true),
          );
    final BootloaderLock? lock = _lock;
    final bool matched = _match != null && _brandEntry != null;
    final BrandUnlock? brandUnlock = lock == null && !matched
        ? brandUnlockFor(device.manufacturer)
        : null;
    final Widget? warning = lock != null
        ? BootloaderLockBanner(lock: lock, compact: widget.compact)
        : brandUnlock != null
        ? BrandUnlockBanner(unlock: brandUnlock, compact: widget.compact)
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: warning == null
          ? card
          : Column(
              children: <Widget>[
                warning,
                const SizedBox(height: 10),
                card,
              ],
            ),
    );
  }
}

class _NotListedSubtitle extends StatelessWidget {
  const _NotListedSubtitle({required this.codename, this.compact = true});

  final String codename;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final MostWantedRepository repo = MostWantedRepository.instance;
    return ListenableBuilder(
      listenable: repo,
      builder: (BuildContext context, _) {
        final MostWantedEntry? entry = repo.entryFor(codename);
        if (!compact) {
          return entry == null
              ? const SizedBox.shrink()
              : Text(mostWantedLine(entry, repo.total));
        }
        return Text(
          entry == null
              ? 'Not listed · tap for options'
              : 'Not listed · #${entry.rank} most wanted',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

class _CompactUnmatchedCard extends StatelessWidget {
  const _CompactUnmatchedCard({required this.device, required this.onDismiss});

  final DetectedDevice device;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final DetectedDevice device = this.device;
    final String search =
        '${device.manufacturer} ${device.model} ${device.codename}'.trim();

    return Card(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerHigh,
      child: ExpansionTile(
        leading: Icon(
          Icons.smartphone_outlined,
          color: scheme.onSurfaceVariant,
        ),
        title: Text(
          'Your phone (${device.codename})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        subtitle: _NotListedSubtitle(codename: device.codename),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'It may still boot a Treble GSI, and community builds or guides '
              'may be available.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 0,
            children: <Widget>[
              TextButton.icon(
                icon: const Icon(Icons.layers_outlined, size: 18),
                label: const Text('Treble & GSI'),
                onPressed: () => context.push(AppRoutes.treble),
              ),
              TextButton.icon(
                icon: const Icon(Icons.forum_outlined, size: 18),
                label: const Text('Search XDA'),
                onPressed: () =>
                    launchXdaDeviceSearch(context, xdaSearchUri(search)),
              ),
              TextButton.icon(
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Community builds'),
                onPressed: () => context.push(
                  '${AppRoutes.communityBuilds}'
                  '?q=${Uri.encodeComponent(device.codename)}',
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.how_to_vote_outlined, size: 18),
                label: const Text('Add my vote'),
                onPressed: () => _askForDevice(context, device),
              ),
              TextButton.icon(
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Dismiss'),
                onPressed: onDismiss,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shown when the detected codename is in the catalog: a brand-tinted card
/// inviting the user straight to their device page.
class _MatchedCard extends StatelessWidget {
  const _MatchedCard({
    required this.device,
    required this.match,
    required this.onView,
    required this.onDismiss,
  });

  final DetectedDevice device;
  final DeviceRef match;
  final VoidCallback onView;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final BrandColors brand = context.brand;
    final TextTheme text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: brand.seed,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onView,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: brand.onSeed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.smartphone_rounded, color: brand.onSeed),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Your device',
                        style: text.labelSmall?.copyWith(
                          color: brand.onSeed.withValues(alpha: 0.75),
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${match.brand} ${match.model}',
                        style: text.titleMedium?.copyWith(
                          color: brand.onSeed,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Codename ${match.codename} - tap to see ROMs '
                        '& recoveries',
                        style: text.bodySmall?.copyWith(
                          color: brand.onSeed.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Dismiss',
                  icon: Icon(
                    Icons.close_rounded,
                    color: brand.onSeed.withValues(alpha: 0.8),
                  ),
                  onPressed: onDismiss,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when the detected phone is not in the catalog: a softer card that
/// points to Treble/GSI and the device-request flow.
class _UnmatchedCard extends StatelessWidget {
  const _UnmatchedCard({required this.device, required this.onDismiss});

  final DetectedDevice device;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.smartphone_outlined, color: scheme.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Your phone (${device.codename}) isn't in the catalog yet",
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Dismiss',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onDismiss,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 36, right: 8),
              child: Text(
                'It may still boot a Treble GSI, and XDA often has builds or '
                'guides for it. You can also add a vote for it.',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 36, right: 8, top: 4),
              child: DefaultTextStyle.merge(
                style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                child: _NotListedSubtitle(
                  codename: device.codename,
                  compact: false,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 28),
              child: Wrap(
                spacing: 8,
                children: <Widget>[
                  TextButton.icon(
                    icon: const Icon(Icons.layers_outlined, size: 18),
                    label: const Text('Treble & GSI'),
                    onPressed: () => context.push(AppRoutes.treble),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.forum_outlined, size: 18),
                    label: const Text('Search XDA'),
                    onPressed: () => launchXdaDeviceSearch(
                      context,
                      xdaSearchUri(
                        '${device.manufacturer} ${device.model} '
                        '${device.codename}',
                      ),
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Community builds'),
                    onPressed: () => context.push(
                      '${AppRoutes.communityBuilds}'
                      '?q=${Uri.encodeComponent(device.codename)}',
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.how_to_vote_outlined, size: 18),
                    label: const Text('Add my vote'),
                    onPressed: () => _askForDevice(context, device),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
