// Covers tool/triage_request.mjs (the decision) and tool/triage_apply.mjs (what
// it does to GitHub) against real catalog data and a mocked API.
//
// Several cases are regressions from real issues: #232 (a model number and a
// codename for different phones, auto-closed against the wrong one), #80 (a
// codename reused across brands), #508/#522 (a different model line under a
// reused codename) and #239 (a recovery name typed as the codename). Closing
// any of those confidently can point someone at builds that brick their phone.
//
// Usage: node tool/triage_request_test.mjs

import { applyAll } from './triage_apply.mjs';
import { catalogMatch, decide, findCanonical, loadIndex } from './triage_request.mjs';

const index = loadIndex();
const triage = ({ title, body = '', labels = [], openIssues = [], number = 1, createdAt = '2026-11-01T00:00:00Z' }) =>
  decide({ number, title, body, labels, createdAt, openIssues, match: catalogMatch(title, body), index, mostWanted: 900 });

const US = "### Is this a US model or carrier variant?\n\nYes, it's a US model or bought from a US carrier";
const OEM = '### Is OEM unlocking (bootloader unlock) available on this device?\n\nYes, OEM unlocking is available or already on';

const cases = [
  ['conflicting model number and codename is never auto-closed (#232)', () => triage({ title: 'Device request: samsung SM-G991B (r0s)' }), (d) => {
    if (d.close) return 'closed a conflicting request';
    if (d.action !== 'needs-info') return `expected needs-info, got ${d.action}`;
    if (!d.comment.includes('SM-G991B') || !d.comment.includes('Galaxy S21')) return 'did not name the real device';
    return null;
  }],
  ['genuinely covered device is answered and closed', () => triage({ title: 'Device request: samsung SM-S901B (r0s)' }), (d) => {
    if (d.action !== 'already-covered' || !d.close) return `got ${d.action}`;
    if (d.stateReason !== 'completed') return 'covered should close as completed';
    if (!d.comment.includes('SM-S901B') || !d.comment.includes('do not flash')) return 'missing the model caveat';
    return null;
  }],
  ['a codename reused across brands is not auto-closed (#80)', () => triage({
    title: 'Device request: xiaomi 2312FPCA6G (emerald)',
    body: '### Brand\n\nXiaomi\n\n### Model\n\nPOCO M6 PRO\n\n### Codename\n\nemerald',
  }), (d) => (d.close || d.action === 'already-covered' ? `closed it as ${d.action}` : null)],
  ['same brand but a different model line is not auto-closed (#508/#522)', () => triage({
    title: 'Moto g power 5g 2023',
    labels: ['device'],
    body: '### Brand\n\nMotorola\n\n### Model\n\nMoto g power 5g\n\n### Codename\n\nKiev',
  }), (d) => (d.close ? `closed it as ${d.action}` : d.comment.includes('power') ? null : 'did not quote the model text')],
  ['unified-build alias resolves to the covered device', () => triage({ title: 'Device request: Xiaomi Redmi 8 (olive)' }),
    (d) => (d.action === 'already-covered' ? null : `olive should resolve to mi439, got ${d.action}`)],
  ['sub-brand is not mistaken for another maker', () => triage({
    title: 'Device request: Redmi Redmi 8 (olive)', body: '### Brand\n\nRedmi\n\n### Codename\n\nolive\n',
  }), (d) => (d.action === 'already-covered' ? null : `got ${d.action}`)],
  ['a recovery name typed as the codename never matches (#239)', () => triage({
    title: 'Device request: OPPO CPH1901 (cph1901)', body: '### Brand\n\noppo\n\n### Model\n\nCPH1901\n\n### Codename\n\ntwrp\n',
  }), (d) => (d.action === 'already-covered' ? 'matched the TWRP placeholder' : null)],
  ['empty-body request from a native client is still read from the title', () => triage({ title: 'Device request: motorola moto g play - 2024 (fogona)' }), (d) => {
    if (d.action !== 'uncovered' || !d.close) return `got ${d.action}`;
    if (!d.labels.includes('brand:motorola')) return `missing brand label: ${d.labels}`;
    if (!d.comment.includes('fogona')) return 'did not name the codename';
    if (!d.comment.includes('Treble & GSI') || !d.comment.includes('#900')) return 'missing next steps or most-wanted link';
    if (!d.comment.includes('play.google.com')) return 'missing rating link';
    return null;
  }],
  ['uncovered device is named from the device dictionary', () => triage({ title: 'Device request: OPPO CPH2579 (op5759l1)' }),
    (d) => (d.comment.includes('A38') ? null : 'did not name the phone')],
  ['codename is read from the last parentheses', () => triage({ title: 'Device request: motorola moto g(20) (java)' }),
    (d) => (d.comment.includes('`java`') ? null : 'missed the codename after a parenthesised model name')],
  ['app title format with a bracketed model number', () => triage({ title: 'Device request: samsung Galaxy A05 [SM-A055F] (a05m)' }),
    (d) => (d.action === 'uncovered' && d.comment.includes('a05m') ? null : `got ${d.action}`)],
  ['stated brand beats a colliding dictionary brand', () => triage({ title: 'Device request: Xiaomi 22041219I (light)' }),
    (d) => (d.labels.includes('brand:xiaomi') ? null : `wrong brand: ${d.labels}`)],
  ['device request with no device asks for details', () => triage({ title: 'Device request: ', labels: ['device'] }),
    (d) => (d.action === 'needs-info' && d.close ? null : `got ${d.action}`)],
  ['blank ROM-form request asks for details', () => triage({ title: 'ROM request: ', labels: ['request'] }),
    (d) => (d.action === 'needs-info' ? null : `got ${d.action}`)],
  ['ROM suggestion with a project link is left for a human', () => triage({
    title: 'ROM request: SomeNewROM', labels: ['request'],
    body: '### Name\n\nSomeNewROM\n\n### Official website or source\n\nhttps://example.org\n',
  }), (d) => (d.action === 'skip' ? null : `got ${d.action}`)],
  ['blocked brand is closed with the unlock explanation', () => triage({ title: 'Device request: vivo V2250 (v2250)' }), (d) => {
    if (d.action !== 'brand-locked' || !d.close) return `got ${d.action}`;
    if (!d.comment.includes('vivo')) return 'did not name the maker';
    return null;
  }],
  ['Honor is brand-locked via the Brand field', () => triage({
    title: 'Device request: ELA-LX2', labels: ['device'], body: '### Brand\n\nHONOR\n\n### Model\n\nELA-LX2',
  }), (d) => (d.action === 'brand-locked' ? null : `got ${d.action}`)],
  ['restricted brand stays a vote but carries a caution', () => triage({ title: 'Device request: realme RMX3630 (re8ddcl1)' }), (d) => {
    if (d.action !== 'uncovered') return `got ${d.action}`;
    if (!d.comment.includes('Deep Testing')) return 'missing the realme caution';
    return null;
  }],
  ['covered device from a blocked brand is still answered as covered', () => triage({ title: 'Device request: Huawei P20 Lite (anne)' }),
    (d) => (d.action === 'brand-locked' && catalogMatch('Device request: Huawei P20 Lite (anne)', '').strength === 'strong' ? 'closed a covered device as brand-locked' : null)],
  ['OnePlus stock name resolves through the new alias', () => triage({ title: 'Device request: OnePlus OnePlus9Pro (OnePlus9Pro)' }),
    (d) => (d.action === 'already-covered' ? null : `oneplus9pro should resolve to lemonadep, got ${d.action}`)],
  ['POCO F5 India variant resolves to marble', () => triage({ title: 'Device request: Xiaomi 23049PCD8I (marblein)' }),
    (d) => (d.action === 'already-covered' ? null : `marblein should resolve to marble, got ${d.action}`)],
  ['US carrier unit is closed as locked', () => triage({ title: 'Device request: samsung SM-S901U (r0q)', body: US }),
    (d) => (d.action === 'us-locked' && d.close ? null : `got ${d.action}`)],
  ['US unit with OEM unlocking gets GSI guidance', () => triage({ title: 'Device request: motorola moto g 2025 (kansas)', body: `${US}\n\n${OEM}` }),
    (d) => (d.action === 'gsi-candidate' && d.comment.includes('Treble GSI') ? null : `got ${d.action}`)],
  ['locked model number alone is enough', () => triage({ title: 'Device request: samsung SM-A015U' }),
    (d) => (d.action === 'us-locked' && d.comment.includes('SM-A015U') ? null : `got ${d.action}`)],
  ['international self-report beats a model guess', () => triage({
    title: 'Device request: samsung SM-A015U', body: "### Is this a US model or carrier variant?\n\nNo, it's an international / global / factory-unlocked model",
  }), (d) => (d.action === 'us-locked' ? 'ignored the reporter saying international' : null)],
  ['already-triaged issue is skipped', () => triage({ title: 'Device request: x (fogona)', labels: ['device', 'uncovered'] }),
    (d) => (d.action === 'skip' ? null : `got ${d.action}`)],
  ['non-request issue is skipped', () => triage({ title: 'App crashes on launch', labels: ['bug'] }),
    (d) => (d.action === 'skip' ? null : `got ${d.action}`)],
  ['duplicate of an older open request folds into it', () => triage({
    number: 20,
    title: 'Device request: Motorola Moto G14 (Cancun)',
    createdAt: '2026-11-02T00:00:00Z',
    openIssues: [{ number: 10, title: 'Device request: Moto G14 (cancun)', body: '', labels: [{ name: 'device' }], createdAt: '2026-10-01T00:00:00Z' }],
  }), (d) => (d.action === 'possible-match' || (d.action === 'duplicate' && d.react === 10) ? null : `got ${d.action}`)],
];

let failed = 0;
for (const [name, run, check] of cases) {
  let problem;
  try {
    problem = check(run());
  } catch (e) {
    problem = `threw: ${e.message}`;
  }
  if (problem) failed += 1;
  console.log(`${problem ? 'FAIL' : 'ok  '}  ${name}${problem ? `\n        ${problem}` : ''}`);
}

// findCanonical: strictly older open siblings only, so two simultaneous issues never close each other.
{
  const open = [
    { number: 5, title: 'Device request: a (fogona)', body: '', labels: [{ name: 'device' }], createdAt: '2026-01-01' },
    { number: 6, title: 'Device request: b (fogona)', body: '', labels: [{ name: 'device' }], createdAt: '2026-01-02' },
  ];
  const older = findCanonical({ number: 6, key: 'fogona', kind: 'codename', createdAt: '2026-01-02', openIssues: open });
  const oldest = findCanonical({ number: 5, key: 'fogona', kind: 'codename', createdAt: '2026-01-01', openIssues: open });
  const ok = older === 5 && oldest === null;
  if (!ok) failed += 1;
  console.log(`${ok ? 'ok  ' : 'FAIL'}  duplicates fold onto the oldest open request only`);
}

// triage_apply: guards and side effects.
async function apply(decision, { state = 'open', labels = [] } = {}) {
  const calls = { comments: [], labels: [], removed: [], closed: null, reactions: [] };
  const github = {
    rest: {
      issues: {
        get: async () => ({ data: { state, labels: labels.map((name) => ({ name })) } }),
        createComment: async ({ issue_number, body }) => calls.comments.push({ issue_number, body }),
        addLabels: async ({ labels: l }) => calls.labels.push(...l),
        removeLabel: async ({ name }) => calls.removed.push(name),
        update: async ({ state: s, state_reason }) => { if (s === 'closed') calls.closed = state_reason; },
      },
      reactions: { createForIssue: async ({ issue_number }) => calls.reactions.push(issue_number) },
    },
  };
  const core = { info: () => {}, warning: () => {} };
  await applyAll({ github, context: { repo: { owner: 'o', repo: 'r' } }, core, decisions: [{ number: 9, ...decision }] });
  return calls;
}

const base = { action: 'uncovered', labels: ['uncovered', 'brand:x'], close: true, stateReason: 'not_planned', comment: 'hi', react: null };
const applyCases = [
  ['applies comment, labels and close', () => apply(base), (c) =>
    c.comments.length === 1 && c.labels.includes('uncovered') && c.closed === 'not_planned' ? null : JSON.stringify(c)],
  ['clears the stale label', () => apply(base, { labels: ['device', 'stale'] }), (c) => (c.removed.includes('stale') ? null : 'kept stale')],
  ['leaves an already-triaged issue alone', () => apply(base, { labels: ['uncovered'] }), (c) => (c.comments.length ? 'commented twice' : null)],
  ['leaves a closed issue alone', () => apply(base, { state: 'closed' }), (c) => (c.comments.length || c.closed ? 'touched a closed issue' : null)],
  ['duplicate +1s the original without commenting there', () => apply({ ...base, action: 'duplicate', react: 4 }), (c) =>
    c.reactions.includes(4) && !c.comments.some((x) => x.issue_number === 4) ? null : JSON.stringify(c)],
  ['skip decisions do nothing', () => apply({ action: 'skip', reason: 'x', labels: [] }), (c) => (c.comments.length ? 'acted on a skip' : null)],
];
for (const [name, run, check] of applyCases) {
  const problem = check(await run());
  if (problem) failed += 1;
  console.log(`${problem ? 'FAIL' : 'ok  '}  ${name}${problem ? `\n        ${problem}` : ''}`);
}

console.log(failed ? `\n${failed} failed` : '\nall triage tests passed');
process.exit(failed ? 1 : 0);
