// Loads tool/data/triage_rules.json, the shared device rules the triage bots
// use. The Dart app keeps the same rules; test/triage_rules_sync_test.dart
// keeps the two in step.

import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const rules = JSON.parse(
  readFileSync(fileURLToPath(new URL('./data/triage_rules.json', import.meta.url)), 'utf8'),
);

const norm = (s) => (s ?? '').toLowerCase().replace(/[\s\-_]+/g, '');

export const codenameAliases = new Map(
  Object.entries(rules.codenameAliases).map(([k, v]) => [norm(k), norm(v)]),
);

export const lockedModels = rules.lockedModels.map(({ region, pattern }) => ({
  region,
  re: new RegExp(pattern),
}));

export const lockCases = rules.lockCases;

export const brandUnlock = new Map(Object.entries(rules.brandUnlock ?? {}));
