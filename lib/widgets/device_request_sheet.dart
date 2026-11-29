import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/most_wanted_repository.dart';
import '../data/watched_devices_repository.dart';
import '../routes.dart';
import '../util/bootloader_lock.dart';
import '../util/brand_unlock.dart';
import '../util/request_project.dart';
import '../util/xda_search.dart';
import 'catalog_card.dart' show xdaSearchUri;

const String kMostWantedUrl =
    'https://github.com/monsiu/Custom-RR/issues?q=is%3Aissue+label%3Amost-wanted';

/// Answers an uncovered device in the app before anything is filed: whether
/// it can be unlocked at all, what the user can do today, where it stands on
/// the most-wanted list, and what a request actually does (adds a vote).
Future<void> showDeviceRequestSheet(
  BuildContext context, {
  required String name,
  String? brand,
  String? model,
  String? codename,
  String? modelNumber,
  BootloaderLock? lock,
}) {
  final String search = <String?>[
    brand,
    model,
    codename,
  ].whereType<String>().where((String s) => s.trim().isNotEmpty).join(' ');
  final String cn = (codename ?? '').trim();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext sheet) => DeviceRequestSheet(
      name: name,
      codename: cn,
      lock: lock,
      brandUnlock: lock == null ? brandUnlockFor(brand) : null,
      onRequest: () => openDeviceRequest(
        brand: brand,
        model: model,
        codename: codename,
        modelNumber: modelNumber,
      ),
      onTreble: () => context.push(AppRoutes.treble),
      onXda: () => launchXdaDeviceSearch(context, xdaSearchUri(search)),
      onCommunity: cn.isEmpty
          ? null
          : () => context.push(
              '${AppRoutes.communityBuilds}?q=${Uri.encodeComponent(cn)}',
            ),
      onMostWanted: () => launchUrl(
        Uri.parse(kMostWantedUrl),
        mode: LaunchMode.externalApplication,
      ),
    ),
  );
}

/// Body of [showDeviceRequestSheet]. Public for widget tests.
class DeviceRequestSheet extends StatelessWidget {
  const DeviceRequestSheet({
    super.key,
    required this.name,
    required this.codename,
    required this.lock,
    required this.brandUnlock,
    required this.onRequest,
    required this.onTreble,
    required this.onXda,
    required this.onCommunity,
    required this.onMostWanted,
  });

  final String name;
  final String codename;
  final BootloaderLock? lock;
  final BrandUnlock? brandUnlock;
  final VoidCallback onRequest;
  final VoidCallback onTreble;
  final VoidCallback onXda;
  final VoidCallback? onCommunity;
  final VoidCallback onMostWanted;

  bool get _cannotFlash =>
      lock != null || brandUnlock?.policy == UnlockPolicy.blocked;

  String get _lockReason {
    final BootloaderLock? lock = this.lock;
    if (lock != null) {
      return 'Your ${lock.model} is a ${lock.region} carrier model with a '
          'bootloader that cannot normally be unlocked.';
    }
    return brandUnlock!.reason;
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    void go(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              _cannotFlash
                  ? 'This phone cannot be flashed'
                  : 'No builds for $name yet',
              style: text.titleLarge,
            ),
            const SizedBox(height: 12),
            if (_cannotFlash)
              Text(
                '$_lockReason Without an unlocked bootloader no ROM, recovery '
                'or GSI can be installed, so a request would not change '
                'anything for this phone. If your exact unit does unlock, XDA '
                'is the place to confirm it.',
                style: text.bodyMedium,
              )
            else ...<Widget>[
              Text(
                'None of the ROM or recovery projects we track publish builds '
                'for this phone. A request does not make a build happen by '
                'itself: it adds your vote to the most-wanted list that ROM '
                'maintainers can see, and you get a comment on GitHub if '
                'support ever lands.',
                style: text.bodyMedium,
              ),
              if (brandUnlock != null) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.warning_amber_rounded,
                      color: scheme.error,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${brandUnlock!.reason} Make sure yours unlocks '
                        'before counting on any build.',
                        style: text.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
              _VoteCount(codename: codename),
              const SizedBox(height: 16),
              Text(
                'Worth trying first',
                style: text.titleSmall?.copyWith(color: scheme.primary),
              ),
              const SizedBox(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.layers_outlined),
                title: const Text('Treble & GSI'),
                subtitle: const Text(
                  'Check whether this phone can run a generic system image.',
                ),
                onTap: () => go(onTreble),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.forum_outlined),
                title: const Text('Search XDA'),
                subtitle: const Text(
                  'Unofficial builds, TWRP ports and guides.',
                ),
                onTap: () => go(onXda),
              ),
              if (onCommunity != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Community builds'),
                  subtitle: const Text('User uploads, unvetted.'),
                  onTap: () => go(onCommunity!),
                ),
              if (codename.isNotEmpty)
                _WatchToggle(codename: codename, label: name),
            ],
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (!_cannotFlash) ...<Widget>[
                  TextButton(
                    onPressed: onMostWanted,
                    child: const Text('See most-wanted list'),
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.how_to_vote_outlined),
                    label: const Text('Add my vote'),
                    onPressed: () => go(onRequest),
                  ),
                ] else
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Got it'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VoteCount extends StatelessWidget {
  const _VoteCount({required this.codename});

  final String codename;

  @override
  Widget build(BuildContext context) {
    final MostWantedRepository repo = MostWantedRepository.instance;
    return ListenableBuilder(
      listenable: repo,
      builder: (BuildContext context, _) {
        final MostWantedEntry? entry = repo.entryFor(codename);
        if (entry == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.how_to_vote_outlined,
                size: 20,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  mostWantedLine(entry, repo.total),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// "#4 of 268 on the most-wanted list, 5 votes so far."
String mostWantedLine(MostWantedEntry entry, int total) {
  final String votes = entry.votes == 1 ? '1 vote' : '${entry.votes} votes';
  final String of = total > 0 ? ' of $total' : '';
  return '#${entry.rank}$of on the most-wanted list, $votes so far.';
}

class _WatchToggle extends StatelessWidget {
  const _WatchToggle({required this.codename, required this.label});

  final String codename;
  final String label;

  @override
  Widget build(BuildContext context) {
    final WatchedDevicesRepository repo = WatchedDevicesRepository.instance;
    return ListenableBuilder(
      listenable: repo,
      builder: (BuildContext context, _) {
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.notifications_active_outlined),
          title: const Text('Tell me when it is added'),
          subtitle: const Text(
            'Checked on this phone each time the catalog updates. Nothing is '
            'sent anywhere.',
          ),
          value: repo.isWatched(codename),
          onChanged: (bool v) =>
              v ? repo.watch(codename, label) : repo.unwatch(codename),
        );
      },
    );
  }
}
