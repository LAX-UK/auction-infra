// Pure decision logic for the sweeper. No I/O: every function takes data and
// returns data, so the rules can be tested without the DigitalOcean API.

export const ADDRESS_RULE = "ip_addr";
export const APP_RULE = "app";

export const FINDING = Object.freeze({
  STALE_ADDRESS: "stale-address",
  UNEXPECTED_RULE: "unexpected-rule",
  APP_RULE_MISSING: "app-rule-missing",
  CLUSTER_OPEN: "cluster-open",
});

function ageMs(rule, now) {
  const created = Date.parse(rule.created_at ?? "");
  return Number.isNaN(created) ? null : now - created;
}

/**
 * Classify the rules of one cluster.
 * - ip_addr rules are temporary; only those with a readable created_at older
 *   than the limit are stale. An unreadable date is never treated as stale.
 * - the only expected standing rule is `app` for the cluster's own app.
 * - any other rule is reported, never removed.
 */
export function classify({ cluster, rules, now, staleAfterMs }) {
  const findings = [];
  const isExpectedApp = (r) => r.type === APP_RULE && r.value === cluster.appId;

  if (rules.length === 0) {
    findings.push({ kind: FINDING.CLUSTER_OPEN, expectedLocked: cluster.expectLocked });
    return findings;
  }

  if (!rules.some(isExpectedApp)) {
    findings.push({ kind: FINDING.APP_RULE_MISSING, appId: cluster.appId });
  }

  for (const rule of rules) {
    if (isExpectedApp(rule)) continue;
    if (rule.type === ADDRESS_RULE) {
      const age = ageMs(rule, now);
      if (age === null) {
        findings.push({ kind: FINDING.UNEXPECTED_RULE, rule, reason: "its creation time cannot be read" });
      } else if (age > staleAfterMs) {
        findings.push({ kind: FINDING.STALE_ADDRESS, rule, ageMs: age });
      }
      continue;
    }
    const reason =
      rule.type === APP_RULE ? "it trusts a different app" : `rule type "${rule.type}" is not a standing rule`;
    findings.push({ kind: FINDING.UNEXPECTED_RULE, rule, reason });
  }
  return findings;
}

/**
 * Work out what enforce mode would write. The result keeps every rule that is
 * not a stale address rule, restores the app rule when it is missing, and is
 * never empty: when the outcome would be an empty list nothing is written.
 */
export function planEnforcement({ cluster, rules, findings }) {
  const stale = findings.filter((f) => f.kind === FINDING.STALE_ADDRESS).map((f) => f.rule);
  const restoreApp = findings.some((f) => f.kind === FINDING.APP_RULE_MISSING) && rules.length > 0;
  const staleUuids = new Set(stale.map((r) => r.uuid));
  const kept = rules.filter((r) => !staleUuids.has(r.uuid));
  // Kept rules carry their uuid so the write names exactly what is being kept.
  const desired = kept.map(({ uuid, type, value }) => ({ uuid, type, value }));
  if (restoreApp) desired.push({ type: APP_RULE, value: cluster.appId });

  if (stale.length === 0 && !restoreApp) return { write: false, remove: [], restoreApp: false, desired, skipped: [] };
  if (desired.length === 0) {
    return {
      write: false,
      remove: [],
      restoreApp: false,
      desired,
      skipped: stale.map((rule) => ({ rule, reason: "removing it would leave the cluster with no rules" })),
    };
  }
  return { write: true, remove: stale, restoreApp, desired, skipped: [] };
}

/** Address rules of a cluster regardless of age, for the prod access log. */
export function addressRules(rules) {
  return rules.filter((r) => r.type === ADDRESS_RULE);
}
