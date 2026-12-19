import { FINDING, isStandingIpRule, standingIpsOf } from "./policy.mjs";

export const LABEL = "db-access";
export const PROD_LOG_TITLE = "Prod database access log";

export const clusterMarker = (clusterId) => `<!-- db-access:${clusterId} -->`;
export const clusterIssueTitle = (cluster) => `Database access: ${cluster.name}`;

const ruleLine = (r) => `\`${r.type}\` \`${r.value}\` (rule \`${r.uuid}\`, created ${r.created_at})`;

function findingLine(f, mode) {
  switch (f.kind) {
    case FINDING.STALE_ADDRESS: {
      const verb = mode === "enforce" ? "Will be removed" : "Would be removed (report mode)";
      return `- Address rule older than the limit: ${ruleLine(f.rule)}. ${verb}.`;
    }
    case FINDING.UNEXPECTED_RULE:
      return `- Unexpected rule, ${f.reason}: ${ruleLine(f.rule)}. Reported only, never removed automatically.`;
    case FINDING.APP_RULE_MISSING: {
      const verb = mode === "enforce" ? "Will be restored" : "Would be restored (report mode)";
      return `- The standing \`app\` rule for app \`${f.appId}\` is missing. ${verb}.`;
    }
    case FINDING.STANDING_IP_MISSING: {
      const verb = mode === "enforce" ? "Will be restored" : "Would be restored (report mode)";
      const which = f.positions.map((p) => `#${p}`).join(", ");
      return `- ${f.positions.length} of ${f.total} standing address rules (${which}, in the configured order) missing. ${verb}.`;
    }
    case FINDING.CLUSTER_OPEN:
      return f.expectedLocked
        ? "- The cluster has no rules at all, but it is expected to be locked. Alert only: the sweeper does not re-lock it."
        : "- The cluster has no rules, so it accepts connections from any address. It is not marked as locked yet. Alert only.";
    default:
      return `- ${f.kind}`;
  }
}

function actionLines(actions) {
  const lines = [];
  for (const r of actions.removed) lines.push(`- Removed address rule ${ruleLine(r)}.`);
  if (actions.restoredApp) lines.push("- Restored the standing `app` rule.");
  if (actions.restoredStandingIps > 0) lines.push(`- Restored ${actions.restoredStandingIps} standing address rule(s).`);
  for (const s of actions.skipped) lines.push(`- Not removed, ${s.reason}: ${ruleLine(s.rule)}.`);
  if (actions.verified === false) lines.push("- The change could not be confirmed after three attempts. It will be retried on the next run.");
  return lines;
}

/** True when this cluster needs an open issue. */
export function needsIssue(findings, actions) {
  return findings.length > 0 || actions.removed.length > 0 || actions.restoredApp || actions.restoredStandingIps > 0 || actions.skipped.length > 0;
}

// A standing address is shown by its position in the configured list, never by value.
function tableValue(cluster, rule) {
  if (!isStandingIpRule(cluster, rule)) return rule.value;
  const normalize = (v) => String(v).replace(/\/32$/, "");
  return `standing address #${standingIpsOf(cluster).findIndex((ip) => normalize(ip) === normalize(rule.value)) + 1}`;
}

/** Deterministic body (no run timestamp) so an unchanged state never edits the issue. */
export function renderIssueBody({ cluster, mode, findings, actions, rules }) {
  const out = [
    clusterMarker(cluster.clusterId),
    `Environment: ${cluster.environment}. Engine: ${cluster.engine}. Cluster: \`${cluster.clusterId}\`. Sweeper mode: **${mode}**${
      mode === "report" ? " (it makes no changes)" : ""
    }.`,
    "",
    "### Findings",
    ...(findings.length > 0 ? findings.map((f) => findingLine(f, mode)) : ["- None at the last check."]),
  ];
  const done = actionLines(actions);
  if (done.length > 0) out.push("", "### Changes made", ...done);
  out.push("", "### Rules at the last check");
  if (rules.length === 0) out.push("No rules.");
  else {
    out.push("| Type | Value | Rule id | Created |", "|---|---|---|---|");
    for (const r of rules) out.push(`| ${r.type} | ${tableValue(cluster, r)} | ${r.uuid} | ${r.created_at} |`);
  }
  out.push("", "This issue is kept up to date by the sweeper and closes by itself when the cluster is clean.");
  return out.join("\n");
}

export const CLEAN_COMMENT = "The cluster is clean at the latest check. Closing.";

export function renderProdAccessComment({ cluster, rule }) {
  return [
    `Prod address rule on ${cluster.name} (\`${cluster.clusterId}\`):`,
    `- address \`${rule.value}\`, rule \`${rule.uuid}\`, created ${rule.created_at}`,
    "- Check that this opening was approved.",
  ].join("\n");
}
