import { planEnforcement } from "./policy.mjs";

const ATTEMPTS = 3;

/**
 * Apply an enforcement plan: read, write, wait, re-read, verify, retry.
 * Every attempt re-plans from a fresh read, so a concurrent change by another
 * job is never overwritten with stale data. An empty list is never written.
 *
 * `classifyFresh(rules)` returns the findings for a fresh read.
 */
export async function applyPlan({ cluster, api, classifyFresh, sleep, jitter, settleMs = 3000 }) {
  const removed = new Map();
  let restoredApp = false;
  let restoredStandingIps = 0;
  const skipped = [];

  for (let attempt = 1; attempt <= ATTEMPTS; attempt += 1) {
    const rules = await api.getRules(cluster.clusterId);
    const plan = planEnforcement({ cluster, rules, findings: classifyFresh(rules) });
    skipped.splice(0, skipped.length, ...plan.skipped);
    if (!plan.write) return { removed: [...removed.values()], restoredApp, restoredStandingIps, skipped, verified: true };

    await api.putRules(cluster.clusterId, plan.desired);
    for (const rule of plan.remove) removed.set(rule.uuid, rule);
    restoredApp = restoredApp || plan.restoreApp;
    restoredStandingIps = Math.max(restoredStandingIps, plan.restoreIps);

    await sleep(settleMs + jitter());
    const after = await api.getRules(cluster.clusterId);
    const stillStale = plan.remove.filter((r) => after.some((a) => a.uuid === r.uuid));
    const keptPresent = plan.desired.every((d) => after.some((a) => a.type === d.type && a.value === d.value));
    if (stillStale.length === 0 && keptPresent) {
      return { removed: [...removed.values()], restoredApp, restoredStandingIps, skipped, verified: true };
    }
  }
  return { removed: [...removed.values()], restoredApp, restoredStandingIps, skipped, verified: false };
}
