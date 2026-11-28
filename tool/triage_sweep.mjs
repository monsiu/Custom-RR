// Runs tool/triage_request.mjs over every open request, oldest first, as one
// backlog sweep. An issue the sweep closes stops counting as an "open
// original" for later duplicates, so nothing gets folded into a closed issue.
//
// Usage: node tool/triage_sweep.mjs <open-issues.json> [most-wanted-number]
// Prints a JSON array of decisions (each with `number`) and a summary on stderr.

import { readFileSync } from 'node:fs';
import { catalogMatch, decide, isRequest, loadIndex } from './triage_request.mjs';

const path = process.argv[2];
if (!path) {
  console.error('usage: node tool/triage_sweep.mjs <open-issues.json> [most-wanted]');
  process.exit(2);
}
const mostWanted = Number(process.argv[3]) || null;
const index = loadIndex();
const labelsOf = (i) => (i.labels ?? []).map((l) => l.name ?? l);

const all = JSON.parse(readFileSync(path, 'utf8'));
let open = [...all];
const decisions = [];

const requests = all
  .filter((i) => isRequest(i.title ?? '', labelsOf(i)))
  .sort((a, b) => (a.createdAt < b.createdAt ? -1 : a.createdAt > b.createdAt ? 1 : a.number - b.number));

for (const issue of requests) {
  const title = issue.title ?? '';
  const body = issue.body ?? '';
  const decision = decide({
    number: issue.number,
    title,
    body,
    labels: labelsOf(issue),
    createdAt: issue.createdAt,
    openIssues: open,
    match: catalogMatch(title, body),
    index,
    mostWanted,
  });
  decisions.push({ number: issue.number, title, ...decision });
  if (decision.close) open = open.filter((i) => i.number !== issue.number);
}

const tally = {};
for (const d of decisions) tally[d.action] = (tally[d.action] ?? 0) + 1;
console.error(`Open requests: ${requests.length}`);
for (const [action, n] of Object.entries(tally).sort((a, b) => b[1] - a[1])) console.error(`  ${action}: ${n}`);
console.log(JSON.stringify(decisions, null, 1));
