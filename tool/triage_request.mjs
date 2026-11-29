// Single decision maker for a newly opened device/ROM/recovery request. Every
// on-open triage rule lives here, applied in a fixed order, so a request gets
// exactly one answer instead of several bots racing to reply.
//
//   1. US / Canada carrier unit         -> us-locked (closed) or gsi-candidate (closed)
//   2. names no device (device form)     -> needs-info (closed)
//   3. covered, codename agrees          -> already-covered (closed)
//   4. covered, but details disagree     -> needs-info (open, asks which phone)
//   5. same device already open          -> duplicate (closed, +1 on the original)
//   6. only near matches in the catalog  -> possible-match (open, for a human)
//   7. not covered                       -> uncovered (closed, demand counted)
//
// Usage (CLI): ISSUE_TITLE=.. ISSUE_BODY=.. ISSUE_NUMBER=.. [MOST_WANTED=<n>] \
//                node tool/triage_request.mjs <open-issues.json>
// Prints { action, labels, close, stateReason, comment, react } as JSON.

import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { detectLockedModel } from './bootloader_lock.mjs';
import { requestKey } from './request_key.mjs';
import { brandUnlock, codenameAliases } from './triage_rules.mjs';

const PLAY_URL = 'https://play.google.com/store/apps/details?id=io.github.monsiu.custom_rr';
const RATING = `If Custom RR helped you out, a quick rating on Google Play goes a long way and helps other people find the app: ${PLAY_URL}`;
const US_YES = "Yes, it's a US model or bought from a US carrier";
const INTL = "No, it's an international / global / factory-unlocked model";
const OEM_YES = 'Yes, OEM unlocking is available or already on';
const REQUEST = /device request|rom request|recovery request|rom or recovery|root solution/i;

export const TRIAGE_LABELS = [
  'already-covered', 'uncovered', 'needs-info', 'possible-match', 'duplicate',
  'us-locked', 'gsi-candidate', 'brand-locked',
];

const UNLOCK_REASON = {
  huawei: 'Huawei stopped issuing bootloader unlock codes in 2018, so its phones from then on cannot normally be unlocked.',
  honor: 'Honor stopped issuing bootloader unlock codes in 2018, so its phones from then on cannot normally be unlocked.',
  vivo: 'vivo (and iQOO) does not offer an official way to unlock the bootloader on its current phones.',
  oppo: 'OPPO only unlocks through its Deep Testing app, and most recent models are refused.',
  realme: 'realme only unlocks through its Deep Testing app, and most recent models are refused.',
  nokia: 'HMD does not offer an official bootloader unlock for most Nokia phones.',
};

const norm = (s) => (s ?? '').toLowerCase().replace(/[\s\-_]+/g, '');

export function isRequest(title = '', labels = []) {
  return REQUEST.test(title) || labels.includes('device') || labels.includes('request');
}

export function isDeviceRequest(title = '', labels = []) {
  return /device request/i.test(title) || labels.includes('device');
}

function field(body, name) {
  const m = (body ?? '').match(new RegExp(`###\\s*${name}\\s*\\n+([^\\n#]+)`, 'i'));
  const v = m ? m[1].trim() : '';
  return v === '_No response_' ? '' : v;
}

// Sub-brands fold into the maker people filter by.
const FAMILIES = {
  xiaomi: ['xiaomi', 'redmi', 'poco'],
  samsung: ['samsung', 'galaxy'],
  motorola: ['motorola', 'moto', 'foxconn'],
  google: ['google', 'pixel'],
  oneplus: ['oneplus'],
  realme: ['realme'],
  oppo: ['oppo'],
  vivo: ['vivo', 'iqoo'],
  honor: ['honor'],
  huawei: ['huawei'],
  infinix: ['infinix'],
  tecno: ['tecno'],
  itel: ['itel'],
  nothing: ['nothing', 'cmf', 'cmfbynothing'],
  sony: ['sony', 'xperia'],
  nokia: ['nokia', 'hmd'],
  zte: ['zte', 'nubia'],
  tcl: ['tcl', 'alcatel'],
  lenovo: ['lenovo'],
  asus: ['asus', 'zenfone'],
  lg: ['lg'],
};

// Label slug for a brand, or '' when the text is not a brand we can trust.
export function brandSlug(brand, knownBrands) {
  const n = norm(brand).replace(/[^a-z0-9]/g, '');
  if (!n) return '';
  for (const [family, members] of Object.entries(FAMILIES)) {
    if (members.some((m) => n === m)) return family;
  }
  return knownBrands?.has(n) ? n.slice(0, 30) : '';
}

// Codename / model lookup in the ~36k-device dictionary, with the same
// fallbacks the app uses (vendor prefix, realme region suffix, aliases).
export function makeIndex(raw) {
  const byModel = new Map();
  const brands = new Set();
  for (const [codename, e] of Object.entries(raw ?? {})) {
    for (const m of e.m ?? []) byModel.set(norm(m), codename);
    if (e.b) brands.add(norm(e.b).replace(/[^a-z0-9]/g, ''));
  }
  const lookup = (q) => {
    const n = norm(q);
    if (!n) return null;
    const candidates = [n];
    const prefixed = n.match(/^(infinix|tecno|itel)(.+)$/);
    if (prefixed) candidates.push(prefixed[2]);
    const regional = n.match(/^(rmx\d{4})[a-z0-9]+$/);
    if (regional) candidates.push(regional[1]);
    for (const c of [...candidates]) if (codenameAliases.has(c)) candidates.push(codenameAliases.get(c));
    for (const c of candidates) if (raw?.[c]) return { codename: c, ...raw[c] };
    const viaModel = byModel.get(n);
    return viaModel ? { codename: viaModel, ...raw[viaModel] } : null;
  };
  return { lookup, brands };
}

// Older open request for the same codename/model key, if any.
export function findCanonical({ number, key, kind, createdAt, openIssues }) {
  if (kind !== 'codename' || !key) return null;
  const older = (i) => i.createdAt < createdAt || (i.createdAt === createdAt && i.number < number);
  const siblings = (openIssues ?? [])
    .filter((i) => i.number !== number)
    .filter((i) => isRequest(i.title ?? '', (i.labels ?? []).map((l) => l.name)))
    .filter((i) => requestKey(i.title ?? '', i.body ?? '').key === key)
    .filter(older)
    .sort((a, b) => (a.createdAt < b.createdAt ? -1 : a.createdAt > b.createdAt ? 1 : a.number - b.number));
  return siblings[0]?.number ?? null;
}

function matchList(match) {
  const by = (kind) => match.matches.filter((m) => m.kind === kind).map((m) => m.name);
  const out = [];
  if (by('roms').length) out.push(`- **ROMs:** ${by('roms').join(', ')}`);
  if (by('recoveries').length) out.push(`- **Recoveries:** ${by('recoveries').join(', ')}`);
  if (by('roots').length) out.push(`- **Root:** ${by('roots').join(', ')}`);
  return out;
}

function conflictEvidence(c, example) {
  switch (c.kind) {
    case 'brand':
      return [
        `- You listed the brand **${c.brandGiven}**.`,
        `- The codename \`${c.codenameGiven}\` belongs to a **${c.brandMatched}** device: \`${example.device}\`.`,
      ];
    case 'ambiguous':
      return [
        `- The codename \`${c.codenameGiven}\` is used by more than one device in the catalog:`,
        ...c.devices.map((d) => `  - \`${d}\``),
      ];
    case 'model-name':
      return [
        `- You listed the model **${c.modelGiven}**.`,
        `- The codename \`${c.codenameGiven}\` belongs to a different device: \`${c.deviceMatched || example.device}\`.`,
        '- Some codenames are reused across unrelated phones, so the name alone is not enough to be sure.',
      ];
    default:
      return [
        `- The model number \`${c.modelNumber}\` is the **${c.modelBrand ? `${c.modelBrand} ` : ''}${c.modelName || c.modelResolvesTo}** (codename \`${c.modelResolvesTo}\`).`,
        `- The codename you listed, \`${c.codenameGiven}\`, belongs to a different device: \`${example.device}\`.`,
      ];
  }
}

const lines = (...parts) => parts.flat().join('\n');

// Pure decision for one issue. `match` is tool/catalog_match.mjs output, `index`
// comes from makeIndex(), `mostWanted` is the digest issue number (optional).
export function decide({ number, title = '', body = '', labels = [], createdAt = '', openIssues = [], match, index, mostWanted }) {
  const skip = (reason) => ({ action: 'skip', reason, labels: [], close: false, comment: '' });
  if (!isRequest(title, labels)) return skip('not a request');
  if (labels.some((l) => TRIAGE_LABELS.includes(l))) return skip('already triaged');

  // A ROM-form request with a project link is a real catalog suggestion for a
  // human; without one it is somebody asking for their own phone.
  const suggestion = !isDeviceRequest(title, labels) && /https?:\/\//.test(field(body, 'Official website or source'));
  const deviceForm = !suggestion;
  const { key, kind } = requestKey(title, body);
  const parens = [...title.matchAll(/\(([^)]+)\)/g)].map((m) => m[1].trim());
  const declared =
    [...parens].reverse().find((p) => /[a-z]/i.test(p) && p.length >= 3 && !/\s/.test(p)) ||
    field(body, 'Codename');
  const known =
    index?.lookup(declared) ?? (kind === 'codename' ? index?.lookup(key) : null) ?? null;
  const titleWord = (title.replace(/^[^:]*:\s*/, '').match(/^[A-Za-z]{3,}/) ?? [''])[0];
  const statedBrand = field(body, 'Brand') || (brandSlug(titleWord, index?.brands) ? titleWord : '');
  const brand =
    brandSlug(field(body, 'Brand'), index?.brands) ||
    brandSlug(titleWord, index?.brands) ||
    brandSlug(known?.b, index?.brands);
  const brandLabels = brand ? [`brand:${brand}`] : [];
  const result = (action, extra) => ({
    action,
    labels: [],
    close: false,
    stateReason: 'not_planned',
    comment: '',
    react: null,
    ...extra,
    labels: [...(extra.labels ?? []), ...brandLabels],
  });

  // 1. Carrier-locked units: the one case where nothing can be flashed.
  const lock = detectLockedModel(title, body);
  const saysUs = body.includes(US_YES);
  if (saysUs || (lock && !body.includes(INTL))) {
    if (body.includes(OEM_YES)) {
      return result('gsi-candidate', {
        labels: ['gsi-candidate'],
        close: true,
        comment: lines(
          'Hey, thanks for filling this out! 🙏',
          '',
          'You marked this as a US / carrier model, which usually means a locked bootloader. But you also said OEM unlocking is available or already on, so your unit is the exception: once the bootloader unlocks, you are not stuck.',
          '',
          'Budget and carrier phones rarely get a dedicated custom ROM. What you almost always can do once unlocked is flash a **Treble GSI**, the universal way to run a clean Android build. The **Treble & GSI** tab in the app explains how to check support and pick the right image, and the **Search XDA** button on your device card finds unofficial builds and guides for your exact model.',
          '',
          ...mostWantedLine(mostWanted),
          'Closing this so the tracker stays tidy; your request still counts toward the most-wanted list, and if a dedicated build ever lands upstream this issue gets a comment. 👍',
          '',
          RATING,
        ),
      });
    }
    const opener = lock
      ? `Quick honest heads-up: your model number \`${lock.model}\` is a ${lock.region === 'Canada' ? 'Canada' : 'US'} carrier Samsung, and that's basically the one case where our hands are tied.`
      : "Quick honest heads-up though: you marked this as a US model / bought from a US carrier, and that's basically the one case where our hands are tied.";
    return result('us-locked', {
      labels: ['us-locked'],
      close: true,
      comment: lines(
        'Hey, thanks a lot for filling this out! 🙏',
        '',
        `${opener} US / Canada carrier phones (Samsung model numbers ending in \`U\`, \`U1\` or \`W\`, and pretty much anything from Verizon, AT&T, T-Mobile and co) ship with the bootloader locked, and Samsung or the carrier don't hand out a way to unlock it. No bootloader unlock means no custom recovery and no custom ROM can be flashed, even when the same phone sold in another region can.`,
        '',
        "Closing this one out, but if your phone actually has a working **OEM unlocking** toggle in Developer options, or it turns out to be an international / factory-unlocked unit, just reply here and we'll take another look. 👍",
      ),
    });
  }

  // 2. Nothing identifies a phone.
  if (!key) {
    if (!deviceForm) return skip('catalog suggestion, needs a human');
    return result('needs-info', {
      labels: ['needs-info'],
      close: true,
      comment: lines(
        'Thanks for the request! 🙏 We could not tell which phone this is for: the request does not include a model number or codename.',
        '',
        "Reply with your device's **model number** (dial `*#06#`, or check **Settings > About phone**) and its **codename** if you know it, and we will reopen and take a look. The in-app request button fills these in automatically if you send it from **Find my phone**.",
      ),
    });
  }

  const example = match?.matches?.[0];

  // 3/4. Already in the catalog.
  if (match?.strength === 'weak' && match.conflict) {
    return result('needs-info', {
      labels: ['needs-info'],
      comment: lines(
        'Hey, thanks for the request! 🙏 Before we answer, we need one thing cleared up, because the details here do not agree on which phone this is:',
        '',
        conflictEvidence(match.conflict, example),
        '',
        'We do not want to point you at builds for the wrong hardware, since flashing a ROM meant for another device can leave you with a phone that will not boot.',
        '',
        'Could you double check which one you have? Dial `*#06#` for the model number, or check **Settings > About phone**. Reply with the model number and we will sort it out. 👍',
        '',
        RATING,
      ),
    });
  }
  if (match?.strength === 'strong') {
    const models = (match.models ?? []).slice(0, 6);
    return result('already-covered', {
      labels: ['already-covered'],
      close: true,
      stateReason: 'completed',
      comment: lines(
        `Hey, thanks for the request! 🙏 Good news: this device is **already in the catalog**. It is listed as \`${example.device}\`.`,
        '',
        'It is covered by:',
        matchList(match),
        '',
        models.length
          ? [
              `Just so we are talking about the same phone, \`${match.term}\` is the model ${models.map((m) => `\`${m}\``).join(', ')}. **If your model number is not in that list, do not flash any of these**, reply here instead and we will find the right entry. You can check yours by dialling \`*#06#\`.`,
              '',
            ]
          : [],
        `In the app, open **Find my phone** and search for the codename \`${match.term}\` (device lists use the codename, so marketing names sometimes miss). Each ROM/recovery card shows its supported-device list.`,
        '',
        'Closing this as already covered. If you meant a *different* variant that reports another codename, reply here and we will take another look. 👍',
        '',
        RATING,
      ),
    });
  }

  // Makers that do not allow unlocking: no request can be fulfilled.
  if (deviceForm && brandUnlock.get(brand) === 'blocked') {
    return result('brand-locked', {
      labels: ['brand-locked'],
      close: true,
      comment: lines(
        'Hey, thanks for the request! 🙏 Honest heads-up first:',
        '',
        `${UNLOCK_REASON[brand] ?? 'This maker does not offer a way to unlock the bootloader.'} Without an unlocked bootloader no custom ROM, recovery or GSI can be installed, so there is nothing we could add that would run on this phone.`,
        '',
        'Closing this one out. If your exact model does have a working **OEM unlocking** toggle in Developer options, reply here with the model number and we will take another look. 👍',
      ),
    });
  }

  // 5. Same device already has an open request.
  const canonical = findCanonical({ number, key, kind, createdAt, openIssues });
  if (canonical) {
    return result('duplicate', {
      labels: ['duplicate'],
      close: true,
      react: canonical,
      comment: lines(
        `Thanks! This is the same device already tracked in #${canonical} (\`${key}\`), so we are folding this into that issue to keep everything in one place.`,
        '',
        `Follow #${canonical} for updates. If you meant a *different* variant that reports another codename, reply there and mention it. 👍`,
      ),
    });
  }

  // 6. Near matches only: a human should decide.
  if (match?.strength === 'weak') {
    return result('possible-match', {
      labels: ['possible-match'],
      comment: lines(
        `Hey, thanks for the request! 🙏 A quick automated check found **similar devices already in the catalog** (matched on \`${match.term}\`):`,
        '',
        match.matches
          .slice(0, 6)
          .map((m) => `- ${m.kind === 'roms' ? 'ROM' : m.kind === 'recoveries' ? 'Recovery' : 'Root'} **${m.name}**: ${m.device}`),
        '',
        'Sometimes a device is listed under a sibling or family codename rather than the one your phone reports. Try searching those in **Find my phone** in the app.',
        '',
        'If none of these is your exact device, a human will take a look. 👍',
        '',
        RATING,
      ),
    });
  }

  // 7. Not covered by anything upstream yet.
  if (!deviceForm) return skip('catalog suggestion, needs a human');
  const makerWord = statedBrand || known?.b || '';
  const model = known?.n ?? '';
  const name = model && makerWord && !norm(model).startsWith(norm(makerWord)) ? `${makerWord} ${model}` : model;
  const rawCodename = known?.codename ?? (declared || (kind === 'codename' ? key : ''));
  const codename = /^[a-z0-9][a-z0-9_.-]{2,}$/i.test(rawCodename) ? rawCodename : '';
  const asked = kind === 'name' ? title.replace(/^[^:]*:\s*/, '').trim().slice(0, 80) : '';
  if (!isDeviceRequest(title, labels) && !name && !codename && !asked) {
    return result('needs-info', {
      labels: ['needs-info'],
      close: true,
      comment: lines(
        'Thanks for the request! 🙏 We could not tell which phone this is for.',
        '',
        "Reply with your device's **model number** (dial `*#06#`, or check **Settings > About phone**) and its **codename** if you know it, and we will reopen and take a look. If you meant to suggest a ROM or recovery project for the catalog, reply with a link to its official site or source.",
      ),
    });
  }
  const identity = name
    ? `Your phone is the **${name}**${codename ? ` (\`${codename}\`)` : ''}.`
    : codename
      ? `Your phone reports the codename \`${codename}\`.`
      : asked && !isDeviceRequest(title, labels)
        ? `You asked about **${asked.replace(/[*`]/g, '')}**.`
        : '';
  return result('uncovered', {
    labels: ['uncovered'],
    close: true,
    comment: lines(
      `${['Thanks for the request! 🙏', identity].filter(Boolean).join(' ')} No ROM or recovery project we track publishes builds for it yet, so there is nothing to add to the catalog right now.`,
      '',
      'What you can try today:',
      '- **Treble & GSI** tab in the app: most phones from the last few years can run a generic system image once the bootloader is unlocked.',
      '- **Search XDA** on your device card: unofficial builds, TWRP ports and guides usually live there.',
      '- **Community ROMs**: user uploads for many devices (unvetted, flash at your own risk).',
      '',
      'Please do not flash a build made for a different codename or model, since that can brick the device.',
      '',
      ...(brandUnlock.get(brand) === 'restricted'
        ? [`Heads-up: ${UNLOCK_REASON[brand]} Check that yours unlocks before counting on any of the above.`, '']
        : []),
      ...mostWantedLine(mostWanted),
      'Closing this so the tracker stays focused. Your request still counts: if an upstream project starts building for this device, it appears in the app automatically and this issue gets a comment. 👍',
      '',
      RATING,
    ),
  });
}

function mostWantedLine(n) {
  return n ? [`Demand is tallied in #${n}, the most-wanted devices list.`, ''] : [];
}

// Runs tool/catalog_match.mjs on one issue (it is a CLI with module-level state).
export function catalogMatch(title, body) {
  const out = execFileSync('node', [fileURLToPath(new URL('./catalog_match.mjs', import.meta.url))], {
    env: { ...process.env, ISSUE_TITLE: title, ISSUE_BODY: body },
    encoding: 'utf8',
    cwd: fileURLToPath(new URL('..', import.meta.url)),
  });
  return JSON.parse(out);
}

export function loadIndex() {
  try {
    return makeIndex(JSON.parse(readFileSync(new URL('../assets/device_index.json', import.meta.url), 'utf8')));
  } catch {
    return makeIndex({});
  }
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const openIssues = process.argv[2] ? JSON.parse(readFileSync(process.argv[2], 'utf8')) : [];
  const number = Number(process.env.ISSUE_NUMBER);
  const title = process.env.ISSUE_TITLE ?? '';
  const body = process.env.ISSUE_BODY ?? '';
  const self = openIssues.find((i) => i.number === number);
  const decision = decide({
    number,
    title,
    body,
    labels: (self?.labels ?? []).map((l) => l.name ?? l),
    createdAt: self?.createdAt ?? new Date().toISOString(),
    openIssues,
    match: catalogMatch(title, body),
    index: loadIndex(),
    mostWanted: Number(process.env.MOST_WANTED) || null,
  });
  console.log(JSON.stringify(decision, null, 2));
}
