// Builds the "Most-wanted devices" digest: every device people have asked for
// that no tracked project builds for yet, ranked by demand (requests plus 👍).
//
// Usage: gh issue list --state all -L 3000 \
//          --json number,title,body,labels,reactionGroups,createdAt > all.json
//        node tool/most_wanted.mjs all.json > body.md

import { readFileSync, writeFileSync } from 'node:fs';
import { requestKey } from './request_key.mjs';
import { brandSlug, isRequest, loadIndex } from './triage_request.mjs';
import { brandUnlock } from './triage_rules.mjs';

const path = process.argv[2];
if (!path) {
  console.error('usage: node tool/most_wanted.mjs <all-issues.json>');
  process.exit(2);
}

const TOP = 60;
const index = loadIndex();
const labelsOf = (i) => (i.labels ?? []).map((l) => l.name ?? l);
const thumbs = (i) => (i.reactionGroups ?? []).find((g) => g.content === 'THUMBS_UP')?.users?.totalCount ?? 0;
const norm = (s) => (s ?? '').toLowerCase().replace(/[\s\-_]+/g, '');

// Every codename the catalog covers, so a device that gained builds after its
// requests were closed drops off the list.
const covered = (() => {
  const set = new Set();
  try {
    const catalog = JSON.parse(readFileSync(new URL('../assets/catalog.json', import.meta.url), 'utf8'));
    for (const kind of ['roms', 'recoveries', 'roots']) {
      for (const entry of catalog[kind] ?? []) {
        for (const d of entry.devices ?? []) {
          for (const part of String(d.codename ?? '').split(/[/,]/)) if (norm(part)) set.add(norm(part));
        }
      }
    }
  } catch {
    /* without the catalog the list just is not filtered */
  }
  return set;
})();

export function rank(issues) {
  const groups = new Map();
  for (const issue of issues) {
    const labels = labelsOf(issue);
    if (!isRequest(issue.title ?? '', labels)) continue;
    if (labels.includes('needs-info') || labels.includes('invalid')) continue;
    const { key, kind } = requestKey(issue.title ?? '', issue.body ?? '');
    if (!key) continue;
    const g = groups.get(key) ?? { key, kind, issues: [], votes: 0, covered: false, locked: false, brands: new Map() };
    g.issues.push(issue);
    g.votes += 1 + thumbs(issue);
    if (labels.includes('already-covered')) g.covered = true;
    if (labels.includes('us-locked') || labels.includes('brand-locked')) g.locked = true;
    for (const l of labels) if (l.startsWith('brand:')) g.brands.set(l.slice(6), (g.brands.get(l.slice(6)) ?? 0) + 1);
    groups.set(key, g);
  }
  return [...groups.values()]
    .filter((g) => !g.covered && !g.locked)
    .filter((g) => ![...g.brands.keys()].some((b) => brandUnlock.get(b) === 'blocked'))
    .filter((g) => {
      const codename = g.kind === 'codename' ? (index.lookup(g.key)?.codename ?? g.key) : '';
      return !(codename && (covered.has(norm(codename)) || covered.has(g.key)));
    })
    .sort((a, b) => b.votes - a.votes || b.issues.length - a.issues.length || a.key.localeCompare(b.key));
}

function describe(g) {
  const known = g.kind === 'codename' ? index.lookup(g.key) : null;
  const reported = [...g.brands.entries()].sort((a, b) => b[1] - a[1])[0]?.[0] || '';
  const brand = reported || brandSlug(known?.b, index.brands) || '';
  // The dictionary reuses some codenames across makers (`a07`); when the
  // reporters' brand disagrees with it, trust the reporters' own title.
  const trustIndex = known && (!reported || brandSlug(known.b, index.brands) === reported);
  const title = g.issues[0].title.replace(/^[^:]*:\s*/, '').replace(/\s*[[(].*$/, '').trim();
  const maker = reported ? reported[0].toUpperCase() + reported.slice(1) : known?.b ?? '';
  const model = known?.n ?? '';
  const name = trustIndex
    ? maker && !norm(model).startsWith(norm(maker)) && !norm(model).startsWith(norm(known.b)) ? `${maker} ${model}` : model
    : title;
  return { name: name.replace(/\|/g, '/').replace(/\s+/g, ' ').slice(0, 60) || g.key, brand, codename: known?.codename ?? (g.kind === 'codename' ? g.key : '') };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const ranked = rank(JSON.parse(readFileSync(path, 'utf8')));
  const rows = ranked.slice(0, TOP).map((g, i) => {
    const d = describe(g);
    const refs = g.issues.map((x) => x.number).sort((a, b) => b - a).slice(0, 4).map((n) => `#${n}`).join(' ');
    return `| ${i + 1} | ${d.name} | ${d.codename ? `\`${d.codename}\`` : ''} | ${d.brand} | ${g.votes} | ${refs} |`;
  });
  const today = new Date().toISOString().slice(0, 10);
  console.log([
    'Devices people have asked for that no ROM or recovery project we track builds for yet, ranked by demand: one point per request plus one per 👍 on a request.',
    '',
    'When an upstream project starts shipping one of these, it lands in the app automatically and the original requests get a comment. Maintainers looking for a device to support: start at the top.',
    '',
    `To add your vote, request your device from **Find my phone** in the app, or 👍 an existing request below. _Updated ${today}; ${ranked.length} devices in total._`,
    '',
    '| # | Device | Codename | Brand | Demand | Requests |',
    '| --- | --- | --- | --- | --- | --- |',
    ...rows,
  ].join('\n'));

  // Machine-readable copy for the app: every ranked codename, not just the top.
  const jsonAt = process.argv.indexOf('--json');
  if (jsonAt > 0 && process.argv[jsonAt + 1]) {
    const devices = {};
    ranked.forEach((g, i) => {
      const codename = describe(g).codename.toLowerCase();
      if (!codename || devices[codename]) return;
      devices[codename] = {
        rank: i + 1,
        votes: g.votes,
        issue: Math.max(...g.issues.map((x) => x.number)),
      };
    });
    writeFileSync(
      process.argv[jsonAt + 1],
      `${JSON.stringify({ _generatedAt: new Date().toISOString(), total: ranked.length, devices }, null, 1)}\n`,
    );
  }
}
