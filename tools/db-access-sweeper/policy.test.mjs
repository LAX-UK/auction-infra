import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { CLUSTER, HOUR, NOW, addr, appRule } from "./fakes.mjs";
import { FINDING, classify, planEnforcement } from "./policy.mjs";

const run = (rules, cluster = CLUSTER) => classify({ cluster, rules, now: NOW, staleAfterMs: 3 * HOUR });
const kinds = (findings) => findings.map((f) => f.kind);

describe("classify", () => {
  it("is clean with only the expected app rule", () => {
    assert.deepEqual(run([appRule]), []);
  });

  it("leaves a fresh address rule alone: that is a job's door", () => {
    assert.deepEqual(run([appRule, addr("a", "203.0.113.5/32", "2026-12-04T11:30:00Z")]), []);
  });

  it("flags an address rule older than three hours as stale", () => {
    const findings = run([appRule, addr("a", "203.0.113.5/32", "2026-12-04T08:59:00Z")]);
    assert.deepEqual(kinds(findings), [FINDING.STALE_ADDRESS]);
    assert.equal(findings[0].rule.uuid, "a");
  });

  it("keeps a rule of exactly three hours (limit is exclusive)", () => {
    assert.deepEqual(run([appRule, addr("a", "203.0.113.5/32", "2026-12-04T09:00:00Z")]), []);
  });

  it("never treats an unreadable creation time as stale", () => {
    const findings = run([appRule, addr("a", "203.0.113.5/32", "not a date")]);
    assert.deepEqual(kinds(findings), [FINDING.UNEXPECTED_RULE]);
  });

  it("flags non-address, non-app rules and an app rule for another app", () => {
    const other = { uuid: "o", type: "app", value: "11111111-1111-1111-1111-111111111111", created_at: "2026-11-01T00:00:00Z" };
    const droplet = { uuid: "d", type: "droplet", value: "42", created_at: "2026-11-01T00:00:00Z" };
    const findings = run([appRule, other, droplet]);
    assert.deepEqual(kinds(findings), [FINDING.UNEXPECTED_RULE, FINDING.UNEXPECTED_RULE]);
  });

  it("reports a missing app rule when other rules exist", () => {
    assert.deepEqual(kinds(run([addr("a", "203.0.113.5/32", "2026-12-04T11:59:00Z")])), [FINDING.APP_RULE_MISSING]);
  });

  it("reports an empty cluster as open, alert only, with whether it should be locked", () => {
    const locked = run([]);
    assert.deepEqual(kinds(locked), [FINDING.CLUSTER_OPEN]);
    assert.equal(locked[0].expectedLocked, true);
    assert.equal(run([], { ...CLUSTER, expectLocked: false })[0].expectedLocked, false);
  });
});

describe("planEnforcement", () => {
  const plan = (rules) => planEnforcement({ cluster: CLUSTER, rules, findings: run(rules) });

  it("removes only stale address rules, by uuid, and keeps everything else", () => {
    const fresh = addr("fresh", "198.51.100.1/32", "2026-12-04T11:50:00Z");
    const stale = addr("stale", "203.0.113.5/32", "2026-12-04T05:00:00Z");
    const result = plan([appRule, fresh, stale]);
    assert.equal(result.write, true);
    assert.deepEqual(result.remove.map((r) => r.uuid), ["stale"]);
    assert.deepEqual(result.desired, [
      { uuid: "u-app", type: "app", value: CLUSTER.appId },
      { uuid: "fresh", type: "ip_addr", value: "198.51.100.1/32" },
    ]);
  });

  it("never removes an unexpected non-address rule", () => {
    const droplet = { uuid: "d", type: "droplet", value: "42", created_at: "2026-01-01T00:00:00Z" };
    const result = plan([appRule, droplet]);
    assert.equal(result.write, false);
    assert.deepEqual(result.remove, []);
  });

  it("restores the app rule when it is missing and the list is not empty", () => {
    const stale = addr("stale", "203.0.113.5/32", "2026-12-04T05:00:00Z");
    const result = plan([stale]);
    assert.equal(result.write, true);
    assert.equal(result.restoreApp, true);
    assert.deepEqual(result.desired, [{ type: "app", value: CLUSTER.appId }]);
  });

  it("does not write when the cluster has no rules at all", () => {
    const result = plan([]);
    assert.equal(result.write, false);
    assert.deepEqual(result.desired, []);
  });

  it("never produces an empty list: skips when the outcome would be empty", () => {
    const stale = addr("stale", "203.0.113.5/32", "2026-12-04T05:00:00Z");
    const noApp = planEnforcement({ cluster: { ...CLUSTER, appId: undefined }, rules: [stale], findings: [{ kind: FINDING.STALE_ADDRESS, rule: stale }] });
    assert.equal(noApp.write, false);
    assert.equal(noApp.skipped.length, 1);
  });
});
