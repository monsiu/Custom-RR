import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/catalog_repository.dart';
import '../data/watched_devices_repository.dart';
import '../models.dart';
import '../routes.dart';

/// Home-screen card that appears once a phone the user is watching shows up
/// in the catalog. Checked against every catalog refresh, entirely on-device.
class WatchedDeviceBanner extends StatelessWidget {
  const WatchedDeviceBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final WatchedDevicesRepository watched = WatchedDevicesRepository.instance;
    final CatalogRepository catalog = CatalogRepository.instance;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[watched, catalog]),
      builder: (BuildContext context, _) {
        final List<({String label, DeviceRef ref})> hits =
            watched.nowCovered(catalog);
        if (hits.isEmpty) return const SizedBox.shrink();
        return Column(
          children: <Widget>[
            for (final ({String label, DeviceRef ref}) hit in hits)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _CoveredCard(label: hit.label, ref: hit.ref),
              ),
          ],
        );
      },
    );
  }
}

class _CoveredCard extends StatelessWidget {
  const _CoveredCard({required this.label, required this.ref});

  final String label;
  final DeviceRef ref;

  void _open(BuildContext context) {
    final CatalogRepository repo = CatalogRepository.instance;
    String? slug;
    for (final DeviceEntry d in repo.devices) {
      if (d.name == ref.brand) {
        slug = d.slug;
        break;
      }
    }
    WatchedDevicesRepository.instance.unwatch(ref.codename);
    if (slug != null) {
      context.push(AppRoutes.deviceModelDetail(slug, ref.codename));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.celebration_outlined, color: scheme.onPrimaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Good news: $label is now in the catalog',
                    style: text.titleSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Dismiss',
                  icon: Icon(Icons.close_rounded, color: scheme.onPrimaryContainer),
                  onPressed: () =>
                      WatchedDevicesRepository.instance.unwatch(ref.codename),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Text(
                'You asked to hear when a project starts building for it.',
                style: text.bodySmall?.copyWith(color: scheme.onPrimaryContainer),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => _open(context),
                child: const Text('See builds'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
