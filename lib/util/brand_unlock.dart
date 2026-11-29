/// Brand-wide bootloader unlock policy, for phones the catalog does not cover.
///
/// Some makers do not let owners unlock the bootloader at all, which rules
/// out every custom ROM, recovery and GSI no matter how much demand there is.
/// Telling people up front saves them a request that cannot be fulfilled.
/// Rules are brand-level and deliberately conservative: copy built on them
/// says a phone "normally" cannot be unlocked and points to model-specific
/// exceptions on XDA. Kept in sync with tool/data/triage_rules.json by
/// test/triage_rules_sync_test.dart.
library;

enum UnlockPolicy {
  /// The maker offers no unlock method for current models.
  blocked,

  /// Unlocking exists but is gated (approval apps, waiting periods) and many
  /// models are refused.
  restricted,
}

class BrandUnlock {
  const BrandUnlock({
    required this.brand,
    required this.policy,
    required this.reason,
  });

  /// Display name of the maker, e.g. `vivo`.
  final String brand;
  final UnlockPolicy policy;

  /// One or two sentences of user-facing explanation.
  final String reason;
}

const Map<String, BrandUnlock> kBrandUnlock = <String, BrandUnlock>{
  'huawei': BrandUnlock(
    brand: 'Huawei',
    policy: UnlockPolicy.blocked,
    reason:
        'Huawei stopped issuing bootloader unlock codes in 2018, so models '
        'from then on cannot normally be unlocked.',
  ),
  'honor': BrandUnlock(
    brand: 'Honor',
    policy: UnlockPolicy.blocked,
    reason:
        'Honor stopped issuing bootloader unlock codes in 2018, so models '
        'from then on cannot normally be unlocked.',
  ),
  'vivo': BrandUnlock(
    brand: 'vivo',
    policy: UnlockPolicy.blocked,
    reason:
        'vivo does not offer an official way to unlock the bootloader on '
        'its current phones.',
  ),
  'iqoo': BrandUnlock(
    brand: 'iQOO',
    policy: UnlockPolicy.blocked,
    reason:
        'iQOO (vivo) does not offer an official way to unlock the '
        'bootloader on its current phones.',
  ),
  'oppo': BrandUnlock(
    brand: 'OPPO',
    policy: UnlockPolicy.restricted,
    reason:
        'OPPO only unlocks through its Deep Testing app, and most recent '
        'models are refused.',
  ),
  'realme': BrandUnlock(
    brand: 'realme',
    policy: UnlockPolicy.restricted,
    reason:
        'realme only unlocks through its Deep Testing app, and most recent '
        'models are refused.',
  ),
  'nokia': BrandUnlock(
    brand: 'Nokia',
    policy: UnlockPolicy.restricted,
    reason:
        'HMD does not offer an official bootloader unlock for most Nokia '
        'phones.',
  ),
};

/// Policy for [manufacturer] as Android reports it (`ro.product.manufacturer`)
/// or as a user typed it, or null when the brand unlocks normally or we have
/// no rule for it.
BrandUnlock? brandUnlockFor(String? manufacturer) {
  final String key =
      (manufacturer ?? '').trim().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  if (key.isEmpty) return null;
  return kBrandUnlock[key];
}
