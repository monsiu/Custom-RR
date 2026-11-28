// Applies triage decisions from tool/triage_request.mjs to GitHub. Kept apart
// from the workflow YAML so tests can drive it with a mock client.
//
// From actions/github-script:
//   const { applyAll } = await import(`${process.env.GITHUB_WORKSPACE}/tool/triage_apply.mjs`);
//   await applyAll({ github, context, core, decisions });

import { TRIAGE_LABELS } from './triage_request.mjs';

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export async function applyOne({ github, owner, repo, core, decision }) {
  const issue_number = decision.number;
  if (decision.action === 'skip') {
    core.info(`#${issue_number}: skip (${decision.reason})`);
    return false;
  }

  // Re-read live state so a re-run or a human edit in the meantime wins.
  const { data } = await github.rest.issues.get({ owner, repo, issue_number });
  const labels = (data.labels ?? []).map((l) => (typeof l === 'string' ? l : l.name));
  if (labels.some((l) => TRIAGE_LABELS.includes(l))) {
    core.info(`#${issue_number}: already triaged; skipping.`);
    return false;
  }
  if (data.state !== 'open') {
    core.info(`#${issue_number}: closed in the meantime; skipping.`);
    return false;
  }

  if (decision.comment) {
    await github.rest.issues.createComment({ owner, repo, issue_number, body: decision.comment });
  }
  try {
    if (decision.labels.length) {
      await github.rest.issues.addLabels({ owner, repo, issue_number, labels: decision.labels });
    }
    if (labels.includes('stale')) {
      await github.rest.issues.removeLabel({ owner, repo, issue_number, name: 'stale' });
    }
    if (decision.close) {
      await github.rest.issues.update({
        owner, repo, issue_number, state: 'closed', state_reason: decision.stateReason,
      });
    }
  } catch (e) {
    core.warning(`#${issue_number}: label/close failed: ${e.message}`);
  }
  if (decision.react) {
    try {
      await github.rest.reactions.createForIssue({ owner, repo, issue_number: decision.react, content: '+1' });
    } catch (e) {
      core.warning(`#${decision.react}: reaction failed: ${e.message}`);
    }
  }
  core.info(`#${issue_number}: ${decision.action}${decision.close ? ' (closed)' : ''}`);
  return true;
}

export async function applyAll({ github, context, core, decisions, delayMs = 0, dryRun = false }) {
  const { owner, repo } = context.repo;
  let applied = 0;
  for (const decision of decisions) {
    if (dryRun) {
      core.info(`#${decision.number}: would ${decision.action} [${decision.labels.join(', ')}]${decision.close ? ' and close' : ''}`);
      continue;
    }
    if (await applyOne({ github, owner, repo, core, decision })) {
      applied += 1;
      // GitHub throttles bursts of comments; space them out on a backlog sweep.
      if (delayMs) await sleep(delayMs);
    }
  }
  return applied;
}
