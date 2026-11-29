import 'package:material_ui/material_ui.dart';

import '../util/brand_unlock.dart';

/// Brand-level unlock warning for a phone the catalog does not cover: red when
/// the maker blocks unlocking outright, amber when it is gated.
class BrandUnlockBanner extends StatelessWidget {
  const BrandUnlockBanner({super.key, required this.unlock, this.compact = false});

  final BrandUnlock unlock;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool blocked = unlock.policy == UnlockPolicy.blocked;
    final Color bg = blocked ? Colors.red.shade700 : Colors.amber.shade700;
    final Color fg = blocked ? Colors.white : Colors.black;
    return Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(compact ? 12 : 14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            blocked ? Icons.lock_outline : Icons.warning_amber_rounded,
            color: fg,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  blocked
                      ? 'Bootloader cannot normally be unlocked'
                      : 'Bootloader unlocking is restricted',
                  style: text.titleSmall?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${unlock.reason} Without an unlocked bootloader no ROM, '
                  'recovery or GSI can be installed. Check XDA for your exact '
                  'model before downloading anything.',
                  style: text.bodySmall?.copyWith(
                    color: fg.withValues(alpha: 0.95),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
