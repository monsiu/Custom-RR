import 'dart:convert';
import 'dart:io';

import 'package:custom_rr/util/bootloader_lock.dart';
import 'package:custom_rr/util/brand_unlock.dart';
import 'package:custom_rr/util/codename_aliases.dart';
import 'package:flutter_test/flutter_test.dart';

// The CI triage bots read tool/data/triage_rules.json; the app reads the Dart
// rules. Either side changing alone would make the bots and the app disagree.
void main() {
  final Map<String, dynamic> rules =
      jsonDecode(File('tool/data/triage_rules.json').readAsStringSync())
          as Map<String, dynamic>;

  test('codename aliases match kCodenameAliases', () {
    expect(
      Map<String, String>.from(rules['codenameAliases'] as Map),
      kCodenameAliases,
    );
  });

  test('brand unlock rules match kBrandUnlock', () {
    expect(
      Map<String, String>.from(rules['brandUnlock'] as Map),
      <String, String>{
        for (final MapEntry<String, BrandUnlock> e in kBrandUnlock.entries)
          e.key: e.value.policy.name,
      },
    );
  });

  test('locked-model patterns agree with bootloaderLockForModel', () {
    final List<(RegExp, String)> patterns = <(RegExp, String)>[
      for (final dynamic p in rules['lockedModels'] as List<dynamic>)
        (RegExp(p['pattern'] as String), p['region'] as String),
    ];
    String? viaJson(String model) {
      final String m = model.trim().toUpperCase().replaceFirst('SAMSUNG-', '');
      for (final (RegExp re, String region) in patterns) {
        if (re.hasMatch(m)) return region;
      }
      return null;
    }

    final Map<String, dynamic> cases = rules['lockCases'] as Map<String, dynamic>;
    for (final MapEntry<String, dynamic> c in cases.entries) {
      expect(bootloaderLockForModel(c.key)?.region, c.value, reason: c.key);
      expect(viaJson(c.key), c.value, reason: '${c.key} (json patterns)');
    }
  });
}
