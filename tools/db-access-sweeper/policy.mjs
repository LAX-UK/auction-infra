// Pure decision logic for the sweeper. No I/O: every function takes data and
// returns data, so the rules can be tested without the DigitalOcean API.

export const ADDRESS_RULE = "ip_addr";
export const APP_RULE = "app";

export const FINDING = Object.freeze({
  STALE_ADDRESS: "stale-address",
  UNEXPECTED_RULE: "unexpected-rule",
  APP_RULE_MISSING: "app-rule-missing",
  STANDING_IP_MISSING: "standing-ip-missing",
  CLUSTER_OPEN: "cluster-open",
});

const normalize = (value) => String(value).replace(/\/32$/, "");

/** Standing addresses configured for the cluster (empty: the app rule is the standing rule). */
export const standingIpsOf = (cluster) => cluster.standingIps ?? [];

/** True for an ip_addr rule that is one of the cluster's configured standing addresses. */
export function isStandingIpRule(cluster, rule) {
  if (rule.type !== ADDRESS_RULE) return false;
  const value = normalize(rule.value);
  return standingIpsOf(cluster).some((ip) => normalize(ip) === value);
}

/** Positions (1-based, as configured) of the standing addresses that no rule carries. Never the values. */
function missingStandingPositions(cluster, rules) {
  const present = new Set(rules.filter((r) => r.type === ADDRESS_RULE).map((r) => normalize(r.value)));
  return standingIpsOf(cluster)
    .map((ip, i) => ({ ip, position: i + 1 }))
    .filter(({ ip }) => !present.has(normalize(ip)));
}

function ageMs(rule, now) {
  const created = Date.parse(rule.created_at ?? "");
  return Number.isNaN(created) ? null : now - created;
}

/**
 * Classify the rules of one cluster.
 * - ip_addr rules are temporary; only those with a readable created_at older
 *   than the limit are stale. An unreadable date is never treated as stale.
 * - the expected standing rule is `app` for the cluster's own app, unless the cluster has
 *   standing addresses: then the standing rules are those ip_addr rules (never stale, never
 *   removed), a missing one is a finding, and an app rule is unexpected (reported, never removed).
 * - any other rule is reported, never removed.
 */
export function classify({ cluster, rules, now, staleAfterMs }) {
  const findings = [];
  const addressMode = standingIpsOf(cluster).length > 0;
  const isExpectedApp = (r) => !addressMode && r.type === APP_RULE && r.value === cluster.appId;

  if (rules.length === 0) {
    findings.push({ kind: FINDING.CLUSTER_OPEN, expectedLocked: cluster.expectLocked });
    return findings;
  }

  if (addressMode) {
    const missing = missingStandingPositions(cluster, rules);
    if (missing.length > 0) {
      findings.push({ kind: FINDING.STANDING_IP_MISSING, positions: missing.map((m) => m.position), total: standingIpsOf(cluster).length });
    }
  } else if (!rules.some(isExpectedApp)) {
    findings.push({ kind: FINDING.APP_RULE_MISSING, appId: cluster.appId });
  }

  for (const rule of rules) {
    if (isExpectedApp(rule) || isStandingIpRule(cluster, rule)) continue;
    if (rule.type === ADDRESS_RULE) {
      const age = ageMs(rule, now);
      if (age === null) {
        findings.push({ kind: FINDING.UNEXPECTED_RULE, rule, reason: "its creation time cannot be read" });
      } else if (age > staleAfterMs) {
        findings.push({ kind: FINDING.STALE_ADDRESS, rule, ageMs: age });
      }
      continue;
    }
    let reason = `rule type "${rule.type}" is not a standing rule`;
    if (rule.type === APP_RULE) {
      reason = addressMode ? "the app is trusted by its standing addresses now, not by the app rule" : "it trusts a different app";
    }
    findings.push({ kind: FINDING.UNEXPECTED_RULE, rule, reason });
  }
  return findings;
}

/**
 * Work out what enforce mode would write. The result keeps every rule that is
 * not a stale address rule, restores the app rule (or, with standing addresses,
 * each missing standing address) when it is missing, and is never empty: when the outcome would be an empty list nothing is written.
 */
export function planEnforcement({ cluster, rules, findings }) {
  const stale = findings.filter((f) => f.kind === FINDING.STALE_ADDRESS).map((f) => f.rule);
  const missingIps = findings.find((f) => f.kind === FINDING.STANDING_IP_MISSING);
  const restoreIps =
    missingIps && rules.length > 0 ? missingStandingPositions(cluster, rules).map(({ ip }) => ip) : [];
  const restoreApp = findings.some((f) => f.kind === FINDING.APP_RULE_MISSING) && rules.length > 0;
  const staleUuids = new Set(stale.map((r) => r.uuid));
  const kept = rules.filter((r) => !staleUuids.has(r.uuid));
  // Kept rules carry their uuid so the write names exactly what is being kept.
  const desired = kept.map(({ uuid, type, value }) => ({ uuid, type, value }));
  if (restoreApp) desired.push({ type: APP_RULE, value: cluster.appId });
  for (const ip of restoreIps) desired.push({ type: ADDRESS_RULE, value: ip });

  if (stale.length === 0 && !restoreApp && restoreIps.length === 0) {
    return { write: false, remove: [], restoreApp: false, restoreIps: 0, desired, skipped: [] };
  }
  if (desired.length === 0) {
    return {
      write: false,
      remove: [],
      restoreApp: false,
      restoreIps: 0,
      desired,
      skipped: stale.map((rule) => ({ rule, reason: "removing it would leave the cluster with no rules" })),
    };
  }
  return { write: true, remove: stale, restoreApp, restoreIps: restoreIps.length, desired, skipped: [] };
}

/**
 * Address rules of a cluster regardless of age, for the prod access log. The cluster's own standing
 * addresses are not openings and are never logged.
 */
export function addressRules(rules, cluster = {}) {
  return rules.filter((r) => r.type === ADDRESS_RULE && !isStandingIpRule(cluster, r));
}
