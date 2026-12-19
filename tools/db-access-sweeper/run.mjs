import { applyPlan } from "./enforce.mjs";
import { addressRules, classify } from "./policy.mjs";
import {
  CLEAN_COMMENT,
  PROD_LOG_TITLE,
  clusterIssueTitle,
  clusterMarker,
  needsIssue,
  renderIssueBody,
  renderProdAccessComment,
} from "./report.mjs";

const NO_ACTIONS = Object.freeze({ removed: [], restoredApp: false, restoredStandingIps: 0, skipped: [], verified: true });

/**
 * Sweep one cluster. Ports: `api` (getRules/putRules) and `issues`
 * (findByMarker/create/update/close/reopen/listComments/comment).
 */
export async function sweepCluster({ cluster, mode, now, staleAfterMs, api, issues, sleep, jitter, log }) {
  const rules = await api.getRules(cluster.clusterId);
  const classifyAt = (list) => classify({ cluster, rules: list, now, staleAfterMs });
  const findings = classifyAt(rules);

  let actions = NO_ACTIONS;
  let shownRules = rules;
  if (mode === "enforce") {
    actions = await applyPlan({ cluster, api, classifyFresh: classifyAt, sleep, jitter });
    if (actions.removed.length > 0 || actions.restoredApp || actions.restoredStandingIps > 0) shownRules = await api.getRules(cluster.clusterId);
  }

  if (cluster.environment === "prod") await recordProdOpenings({ cluster, rules, issues });

  const body = renderIssueBody({ cluster, mode, findings, actions, rules: shownRules });
  await syncIssue({ cluster, open: needsIssue(findings, actions), body, issues, log });
  return { cluster: cluster.name, findings: findings.length, actions };
}

async function syncIssue({ cluster, open, body, issues, log }) {
  const existing = await issues.findByMarker(clusterMarker(cluster.clusterId));
  if (!open) {
    if (existing && existing.state === "open") {
      await issues.comment(existing.number, CLEAN_COMMENT);
      await issues.close(existing.number);
      log(`${cluster.name}: clean, issue #${existing.number} closed`);
    } else log(`${cluster.name}: clean`);
    return;
  }
  if (!existing) {
    const created = await issues.create(clusterIssueTitle(cluster), body);
    log(`${cluster.name}: issue #${created.number} opened`);
    return;
  }
  if (existing.state === "closed") await issues.reopen(existing.number);
  if (existing.body !== body) await issues.update(existing.number, body);
  log(`${cluster.name}: issue #${existing.number} ${existing.body === body ? "unchanged" : "updated"}`);
}

/** Every prod address rule, whatever its age, is logged once on a rolling issue. */
async function recordProdOpenings({ cluster, rules, issues }) {
  const openings = addressRules(rules, cluster);
  if (openings.length === 0) return;
  const logIssue = (await issues.findByTitle(PROD_LOG_TITLE)) ?? (await issues.create(PROD_LOG_TITLE, "Every address rule seen on a prod cluster is recorded here once."));
  if (logIssue.state === "closed") await issues.reopen(logIssue.number);
  const known = (await issues.listComments(logIssue.number)).join("\n");
  for (const rule of openings) {
    if (!known.includes(rule.uuid)) await issues.comment(logIssue.number, renderProdAccessComment({ cluster, rule }));
  }
}

/** Sweep every cluster; a failure on one never stops the others. */
export async function sweepAll({ clusters, ...deps }) {
  const results = [];
  const failures = [];
  for (const cluster of clusters) {
    try {
      results.push(await sweepCluster({ cluster, ...deps }));
    } catch (error) {
      failures.push({ cluster: cluster.name, message: error instanceof Error ? error.message : String(error) });
      deps.log(`${cluster.name}: failed, ${failures.at(-1).message}`);
    }
  }
  return { results, failures };
}
