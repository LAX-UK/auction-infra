import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { CLUSTER, HOUR, NOW, addr, appRule, fakeApi, fakeIssues } from "./fakes.mjs";
import { PROD_LOG_TITLE, clusterMarker } from "./report.mjs";
import { sweepAll, sweepCluster } from "./run.mjs";

const stale = addr("stale", "203.0.113.5/32", "2026-12-04T05:00:00Z");
const base = { now: NOW, staleAfterMs: 3 * HOUR, sleep: async () => {}, jitter: () => 0, log: () => {} };
const sweep = (over) => sweepCluster({ cluster: CLUSTER, mode: "report", ...base, ...over });

describe("report mode", () => {
  it("opens one issue, describes what it would remove, and writes nothing", async () => {
    const api = fakeApi([appRule, stale]);
    const issues = fakeIssues();
    await sweep({ api, issues });
    assert.equal(api.state.writes.length, 0);
    assert.equal(issues.list.length, 1);
    const [issue] = issues.list;
    assert.equal(issue.title, "Database access: lax-test-postgres");
    assert.match(issue.body, /Would be removed \(report mode\)/);
    assert.match(issue.body, /203\.0\.113\.5\/32/);
    assert.ok(issue.body.includes(clusterMarker(CLUSTER.clusterId)));
  });

  it("does not edit the issue again when nothing changed, and never opens a second one", async () => {
    const api = fakeApi([appRule, stale]);
    const issues = fakeIssues();
    await sweep({ api, issues });
    const edits = [];
    const update = issues.update;
    issues.update = async (...a) => {
      edits.push(a);
      return update(...a);
    };
    await sweep({ api, issues });
    assert.equal(issues.list.length, 1);
    assert.equal(edits.length, 0);
  });

  it("closes the issue once the cluster is clean", async () => {
    const issues = fakeIssues();
    await sweep({ api: fakeApi([appRule, stale]), issues });
    await sweep({ api: fakeApi([appRule]), issues });
    assert.equal(issues.list[0].state, "closed");
    assert.equal(issues.list[0].comments.length, 1);
  });

  it("reopens the same issue if the problem returns", async () => {
    const issues = fakeIssues();
    await sweep({ api: fakeApi([appRule, stale]), issues });
    await sweep({ api: fakeApi([appRule]), issues });
    await sweep({ api: fakeApi([appRule, stale]), issues });
    assert.equal(issues.list.length, 1);
    assert.equal(issues.list[0].state, "open");
  });

  it("reports an open cluster without touching it", async () => {
    const api = fakeApi([]);
    const issues = fakeIssues();
    await sweep({ api, issues, mode: "enforce" });
    assert.equal(api.state.writes.length, 0);
    assert.match(issues.list[0].body, /no rules/);
  });

  it("stays quiet for a clean cluster with no existing issue", async () => {
    const issues = fakeIssues();
    await sweep({ api: fakeApi([appRule]), issues });
    assert.equal(issues.list.length, 0);
  });
});

describe("enforce mode", () => {
  it("removes the stale rule by uuid, keeps the rest, and records the change", async () => {
    const fresh = addr("fresh", "198.51.100.1/32", "2026-12-04T11:50:00Z");
    const api = fakeApi([appRule, fresh, stale]);
    const issues = fakeIssues();
    await sweep({ api, issues, mode: "enforce" });
    assert.equal(api.state.writes.length, 1);
    assert.deepEqual(api.rules.map((r) => r.uuid), ["u-app", "fresh"]);
    assert.match(issues.list[0].body, /Removed address rule/);
  });

  it("retries when a concurrent write brings the stale rule back, then verifies", async () => {
    const api = fakeApi([appRule, stale], { dropWrites: 1 });
    await sweep({ api, issues: fakeIssues(), mode: "enforce" });
    assert.equal(api.state.writes.length, 2);
    assert.deepEqual(api.rules.map((r) => r.uuid), ["u-app"]);
  });

  it("never writes an empty list, even when only a stale rule exists", async () => {
    const api = fakeApi([stale]);
    await sweep({ api, issues: fakeIssues(), mode: "enforce" });
    assert.ok(api.state.writes.every((w) => w.length > 0));
    assert.deepEqual(api.rules.map((r) => r.type), ["app"]);
  });

  it("restores a missing app rule", async () => {
    const api = fakeApi([addr("fresh", "198.51.100.1/32", "2026-12-04T11:50:00Z")]);
    await sweep({ api, issues: fakeIssues(), mode: "enforce" });
    assert.ok(api.rules.some((r) => r.type === "app" && r.value === CLUSTER.appId));
  });
});

describe("prod access log", () => {
  const prod = { ...CLUSTER, name: "lax-prod-postgres", environment: "prod" };
  it("comments each prod address rule once, whatever its age", async () => {
    const fresh = addr("fresh-1", "198.51.100.1/32", "2026-12-04T11:55:00Z");
    const api = fakeApi([appRule, fresh]);
    const issues = fakeIssues();
    await sweep({ cluster: prod, api, issues });
    await sweep({ cluster: prod, api, issues });
    const log = issues.list.find((i) => i.title === PROD_LOG_TITLE);
    assert.equal(log.comments.length, 1);
    assert.match(log.comments[0], /fresh-1/);
  });

  it("does not log test rules", async () => {
    const issues = fakeIssues();
    await sweep({ api: fakeApi([appRule, stale]), issues });
    assert.equal(issues.list.find((i) => i.title === PROD_LOG_TITLE), undefined);
  });
});

describe("sweepAll", () => {
  it("keeps going after one cluster fails and reports the failure", async () => {
    const good = { ...CLUSTER, clusterId: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", name: "good" };
    const bad = { ...CLUSTER, name: "bad" };
    const apis = { [bad.clusterId]: null, [good.clusterId]: fakeApi([appRule]) };
    const api = {
      getRules: (id) => {
        if (!apis[id]) throw new Error("reading trusted sources failed with HTTP 500");
        return apis[id].getRules();
      },
      putRules: () => {},
    };
    const { results, failures } = await sweepAll({ clusters: [bad, good], mode: "report", ...base, api, issues: fakeIssues() });
    assert.equal(results.length, 1);
    assert.deepEqual(failures.map((f) => f.cluster), ["bad"]);
  });
});

describe("deterministic issue body", () => {
  it("does not edit the issue as time passes with the same state", async () => {
    const api = fakeApi([appRule, stale]);
    const issues = fakeIssues();
    await sweep({ api, issues });
    const edits = [];
    const update = issues.update;
    issues.update = async (...a) => (edits.push(a), update(...a));
    await sweep({ api, issues, now: NOW + 5 * HOUR });
    assert.equal(edits.length, 0);
  });
});

describe("standing addresses", () => {
  const cluster = { ...CLUSTER, standingIps: ["10.114.0.5", "10.114.0.6"] };
  const ip1 = addr("s1", "10.114.0.5", "2026-11-01T00:00:00Z");
  const ip2 = addr("s2", "10.114.0.6", "2026-11-01T00:00:00Z");
  const run = (over) => sweepCluster({ cluster, mode: "report", ...base, ...over });

  it("is clean and opens no issue when the standing addresses are all there", async () => {
    const api = fakeApi([ip1, ip2]);
    const issues = fakeIssues();
    await run({ api, issues, mode: "enforce" });
    assert.equal(api.state.writes.length, 0);
    assert.equal(issues.list.length, 0);
  });

  it("reports a missing standing address without printing any address", async () => {
    const issues = fakeIssues();
    const lines = [];
    await run({ api: fakeApi([ip1]), issues, log: (l) => lines.push(l) });
    const body = issues.list[0].body;
    assert.match(body, /1 of 2 standing address rules \(#2/);
    assert.match(body, /standing address #1/);
    assert.ok(!body.includes("10.114.0"), "the issue must not carry standing addresses");
    assert.ok(!lines.join("\n").includes("10.114.0"), "the log must not carry standing addresses");
  });

  it("restores the missing standing address in enforce mode and keeps the rest", async () => {
    const api = fakeApi([ip1, appRule]);
    const issues = fakeIssues();
    await run({ api, issues, mode: "enforce" });
    assert.deepEqual(api.rules.map((r) => r.value).sort(), ["10.114.0.5", "10.114.0.6", CLUSTER.appId].sort());
    assert.match(issues.list[0].body, /Restored 1 standing address rule/);
    assert.ok(!issues.list[0].body.includes("10.114.0"));
  });

  it("reports an app rule as unexpected and never removes it", async () => {
    const api = fakeApi([appRule, ip1, ip2]);
    const issues = fakeIssues();
    await run({ api, issues, mode: "enforce" });
    assert.equal(api.state.writes.length, 0);
    assert.ok(api.rules.some((r) => r.type === "app"));
    assert.match(issues.list[0].body, /Unexpected rule/);
  });

  it("never logs standing addresses on the prod access log", async () => {
    const prod = { ...cluster, name: "lax-prod-postgres", environment: "prod" };
    const issues = fakeIssues();
    await run({ cluster: prod, api: fakeApi([ip1, ip2]), issues });
    assert.equal(issues.list.find((i) => i.title === PROD_LOG_TITLE), undefined);
  });
});

describe("firewall holds private egress rules the sweeper has no standing addresses for", () => {
  const old = "2026-01-01T00:00:00Z";
  const egress = [addr("e1", "10.114.0.5", old), addr("e2", "10.114.0.6", old)];
  const noIps = { ...CLUSTER, standingIps: [] };

  it("enforce writes nothing, restores no app rule, and never prints the addresses", async () => {
    const api = fakeApi(egress);
    const issues = fakeIssues();
    const lines = [];
    await sweepCluster({ cluster: noIps, mode: "enforce", ...base, api, issues, log: (l) => lines.push(l) });
    assert.equal(api.state.writes.length, 0);
    assert.deepEqual(api.rules.map((r) => r.value), ["10.114.0.5", "10.114.0.6"]);
    const body = issues.list[0].body;
    assert.match(body, /private-range address rule that is not a configured standing address/);
    assert.ok(!body.includes("10.114.0") && !lines.join("\n").includes("10.114.0"), "no address in the issue or the log");
    assert.ok(!/restored/i.test(body));
  });

  it("enforce still removes a stale public door and keeps the egress rules", async () => {
    const api = fakeApi([...egress, addr("door", "203.0.113.5/32", old)]);
    await sweepCluster({ cluster: noIps, mode: "enforce", ...base, api, issues: fakeIssues() });
    assert.deepEqual(api.rules.map((r) => r.value).sort(), ["10.114.0.5", "10.114.0.6"]);
    assert.ok(!api.rules.some((r) => r.type === "app"));
  });

  it("also protects an old private CIDR rule: report never prints it, enforce writes nothing and adds no app rule", async () => {
    const cidr = [addr("net20", "10.114.16.0/20", old), addr("net24", "192.168.7.0/24", old)];
    const reportApi = fakeApi(cidr);
    const issues = fakeIssues();
    const lines = [];
    await sweepCluster({ cluster: noIps, mode: "report", ...base, api: reportApi, issues, log: (l) => lines.push(l) });
    const shown = JSON.stringify(issues.list) + lines.join("\n");
    assert.ok(!shown.includes("10.114.16") && !shown.includes("192.168.7"), "the value is never printed");
    assert.match(issues.list[0].body, /private-range address rule that is not a configured standing address/);
    assert.ok(!/Address rule older than the limit/.test(issues.list[0].body));
    assert.equal(reportApi.state.writes.length, 0);

    const enforceApi = fakeApi(cidr);
    await sweepCluster({ cluster: noIps, mode: "enforce", ...base, api: enforceApi, issues: fakeIssues(), log: () => {} });
    assert.equal(enforceApi.state.writes.length, 0);
    assert.ok(!enforceApi.rules.some((r) => r.type === "app"));
  });

  it("never prints a private address with a too-wide prefix, but shows a public range", async () => {
    const issues = fakeIssues();
    const lines = [];
    const rules = [addr("wide", "10.114.0.5/7", old), addr("open", "0.0.0.0/0", old)];
    await sweepCluster({ cluster: noIps, mode: "report", ...base, api: fakeApi(rules), issues, log: (l) => lines.push(l) });
    const shown = JSON.stringify(issues.list) + lines.join("\n");
    assert.ok(!shown.includes("10.114.0"), "the private value is never printed");
    assert.ok(shown.includes("0.0.0.0/0"), "a public range is shown");
  });

  it("logs a prod private-range rule on the access log without its value", async () => {
    const prod = { ...noIps, environment: "prod", name: "lax-prod-postgres" };
    const issues = fakeIssues();
    await sweepCluster({ cluster: prod, mode: "report", ...base, api: fakeApi(egress), issues });
    const log = issues.list.find((i) => i.title === PROD_LOG_TITLE);
    assert.ok(log && log.comments.length === 2);
    assert.ok(!JSON.stringify(log).includes("10.114.0"));
  });
});
