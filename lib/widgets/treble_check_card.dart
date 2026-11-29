import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../util/treble_check.dart';

/// Reads this phone's Treble properties and says which GSI to download.
/// Renders nothing off Android. [debugReport] skips the platform call (tests).
class TrebleCheckCard extends StatefulWidget {
  const TrebleCheckCard({super.key, this.debugReport});

  @visibleForTesting
  final TrebleReport? debugReport;

  @override
  State<TrebleCheckCard> createState() => _TrebleCheckCardState();
}

class _TrebleCheckCardState extends State<TrebleCheckCard> {
  TrebleReport? _report;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    if (widget.debugReport != null) {
      _report = widget.debugReport;
      _done = true;
    } else if (TrebleCheck.isSupported) {
      TrebleCheck.read().then((TrebleReport? r) {
        if (!mounted) return;
        setState(() {
          _report = r;
          _done = true;
        });
      });
    } else {
      _done = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final TrebleReport? r = _report;
    if (_done && r == null) return const SizedBox.shrink();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: r == null
            ? const Row(
                children: <Widget>[
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text('Checking this phone...'),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        r.treble ? Icons.check_circle_outline : Icons.block,
                        color: scheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          r.headline,
                          style: text.titleMedium?.copyWith(
                            color: scheme.onSecondaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (!r.treble)
                    Text(
                      'Generic system images need Project Treble, which this '
                      'phone does not report. Look for a device-specific ROM '
                      'on XDA instead.',
                      style: text.bodyMedium?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    )
                  else ..._details(context, r),
                ],
              ),
      ),
    );
  }

  List<Widget> _details(BuildContext context, TrebleReport r) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final TextStyle? body = text.bodyMedium?.copyWith(
      color: scheme.onSecondaryContainer,
    );
    final String? tag = r.imageTag;
    return <Widget>[
      _Row(label: 'Architecture', value: switch (r.arch) {
        GsiArch.arm64 => 'arm64',
        GsiArch.arm32 => '32-bit (arm32_binder64 likely)',
        GsiArch.x86_64 => 'x86_64',
        GsiArch.unknown => 'Unknown',
      }),
      _Row(label: 'Partitions', value: r.abSlots ? 'A/B (two slots)' : 'A-only'),
      _Row(label: 'System-as-root', value: r.systemAsRoot ? 'Yes' : 'No'),
      _Row(
        label: 'Dynamic partitions',
        value: r.dynamicPartitions ? 'Yes, flash from fastbootd' : 'No',
      ),
      if (r.minAndroid != null)
        _Row(label: 'GSI version', value: '${r.minAndroid} or newer'),
      if (tag != null) ...<Widget>[
        const SizedBox(height: 10),
        Text('Look for images tagged', style: body),
        const SizedBox(height: 4),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            Clipboard.setData(ClipboardData(text: tag));
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              SnackBar(content: Text('Copied $tag')),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SelectableText(
                  tag,
                  style: text.titleMedium?.copyWith(
                    fontFamily: 'monospace',
                    color: scheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.copy_rounded, size: 16, color: scheme.onSecondaryContainer),
              ],
            ),
          ),
        ),
        Text(
          '(`vN` is vanilla, `gN` includes Google apps.) The bootloader must be '
          'unlocked before any GSI can be flashed.',
          style: text.bodySmall?.copyWith(color: scheme.onSecondaryContainer),
        ),
      ],
    ];
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: text.bodyMedium?.copyWith(
                color: scheme.onSecondaryContainer.withValues(alpha: 0.8),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: text.bodyMedium?.copyWith(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
