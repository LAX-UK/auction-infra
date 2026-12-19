import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { CLUSTER, HOUR, NOW, addr, appRule } from "./fakes.mjs";
import { FINDING, addressRules, classify, planEnforcement } from "./policy.mjs";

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

describe("standing addresses", () => {
  const withIps = { ...CLUSTER, standingIps: ["10.114.0.5", "10.114.0.6/32"] };
  const ip1 = addr("s1", "10.114.0.5", "2026-11-01T00:00:00Z");
  const ip2 = addr("s2", "10.114.0.6", "2026-11-01T00:00:00Z");
  const runIps = (rules) => classify({ cluster: withIps, rules, now: NOW, staleAfterMs: 3 * HOUR });
  const planIps = (rules) => planEnforcement({ cluster: withIps, rules, findings: runIps(rules) });

  it("is clean with every standing address and no app rule, however old they are", () => {
    assert.deepEqual(runIps([ip1, ip2]), []);
  });

  it("treats an address and the same address with /32 as one", () => {
    assert.deepEqual(runIps([addr("s1", "10.114.0.5/32", "2026-01-01T00:00:00Z"), ip2]), []);
  });

  it("no longer expects the app rule, and reports it as unexpected without removing it", () => {
    const findings = runIps([appRule, ip1, ip2]);
    assert.deepEqual(kinds(findings), [FINDING.UNEXPECTED_RULE]);
    assert.match(findings[0].reason, /standing addresses/);
    const result = planIps([appRule, ip1, ip2]);
    assert.equal(result.write, false);
    assert.deepEqual(result.remove, []);
  });

  it("reports a missing standing address by position, never by value", () => {
    const findings = runIps([ip1]);
    assert.deepEqual(kinds(findings), [FINDING.STANDING_IP_MISSING]);
    assert.deepEqual(findings[0].positions, [2]);
    assert.ok(!JSON.stringify(findings).includes("10.114.0"));
  });

  it("does not report the app rule as missing", () => {
    assert.ok(!kinds(runIps([ip1])).includes(FINDING.APP_RULE_MISSING));
  });

  it("restores a missing standing address and keeps every other rule", () => {
    const fresh = addr("fresh", "198.51.100.1/32", "2026-12-04T11:50:00Z");
    const result = planIps([ip1, appRule, fresh]);
    assert.equal(result.write, true);
    assert.equal(result.restoreApp, false);
    assert.equal(result.restoreIps, 1);
    assert.deepEqual(result.desired.map((d) => d.value), ["10.114.0.5", CLUSTER.appId, "198.51.100.1/32", "10.114.0.6/32"]);
  });

  it("still removes a stale ordinary address rule but never a standing one", () => {
    const stale = addr("stale", "203.0.113.5/32", "2026-12-04T05:00:00Z");
    const result = planIps([ip1, ip2, stale]);
    assert.deepEqual(result.remove.map((r) => r.uuid), ["stale"]);
    assert.deepEqual(result.desired.map((d) => d.uuid), ["s1", "s2"]);
  });

  it("does not write when the cluster has no rules at all", () => {
    assert.deepEqual(kinds(runIps([])), [FINDING.CLUSTER_OPEN]);
    assert.equal(planIps([]).write, false);
  });

  it("keeps the app rule behaviour when standing addresses are absent", () => {
    const noIps = { ...CLUSTER, standingIps: [] };
    assert.deepEqual(kinds(classify({ cluster: noIps, rules: [addr("a", "198.51.100.5", "2026-12-04T11:59:00Z")], now: NOW, staleAfterMs: 3 * HOUR })), [FINDING.APP_RULE_MISSING]);
  });

  describe("private-range address rules that are not configured standing addresses", () => {
    const old = "2026-01-01T00:00:00Z";
    const egress = [addr("e1", "10.114.0.5", old), addr("e2", "10.114.0.6/32", old)];
    const noIps = { ...CLUSTER, standingIps: [] };

    it("are reported as unexpected, never stale, and the app rule is not reported missing", () => {
      const findings = run(egress, noIps);
      assert.deepEqual(kinds(findings), [FINDING.UNEXPECTED_RULE, FINDING.UNEXPECTED_RULE]);
      assert.ok(!kinds(findings).includes(FINDING.STALE_ADDRESS));
    });

    it("are never removed and the app rule is not restored over them", () => {
      const findings = run(egress, noIps);
      const plan = planEnforcement({ cluster: noIps, rules: egress, findings });
      assert.equal(plan.write, false);
      assert.equal(plan.restoreApp, false);
    });

    it("are kept, with their ids, when a stale public door is removed next to them", () => {
      const rules = [...egress, addr("door", "203.0.113.5/32", old)];
      const plan = planEnforcement({ cluster: noIps, rules, findings: run(rules, noIps) });
      assert.equal(plan.write, true);
      assert.deepEqual(plan.remove.map((r) => r.uuid), ["door"]);
      assert.deepEqual(plan.desired.map((d) => d.uuid).sort(), ["e1", "e2"]);
      assert.equal(plan.restoreApp, false);
    });

    it("do not cover a range wider than its private block: it goes stale and the app rule is reported missing", () => {
      const findings = run([addr("wide", "10.0.0.0/7", old)], noIps);
      assert.deepEqual(kinds(findings).sort(), [FINDING.APP_RULE_MISSING, FINDING.STALE_ADDRESS].sort());
    });

    it("stay protected when the configured standing addresses differ", () => {
      const other = { ...CLUSTER, standingIps: ["10.114.0.9"] };
      const findings = run(egress, other);
      const plan = planEnforcement({ cluster: other, rules: egress, findings });
      assert.ok(plan.desired.some((d) => d.uuid === "e1") && plan.desired.some((d) => d.uuid === "e2"));
      assert.deepEqual(plan.remove, []);
    });
  });

  it("leaves standing addresses out of the prod access log", () => {
    const fresh = addr("fresh", "198.51.100.1/32", "2026-12-04T11:50:00Z");
    assert.deepEqual(addressRules([ip1, ip2, fresh], withIps).map((r) => r.uuid), ["fresh"]);
  });
});
