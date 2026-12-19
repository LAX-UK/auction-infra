import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { clustersForEnvironment, parseClusters, parseEnvironment, parseMode, parseStaleAfterMs } from "./config.mjs";

const entry = {
  environment: "test",
  engine: "valkey",
  cluster_id: "4e9b6eb7-25fc-4e29-9ebb-ad343b161918",
  app_id: "d8f9fadc-e218-4ab7-a30b-021ce9a36930",
};

describe("config", () => {
  it("defaults to report mode and rejects unknown modes", () => {
    assert.equal(parseMode(undefined), "report");
    assert.equal(parseMode(""), "report");
    assert.equal(parseMode("Enforce"), "enforce");
    assert.throws(() => parseMode("on"));
  });

  it("defaults the limit to three hours and rejects bad values", () => {
    assert.equal(parseStaleAfterMs(undefined), 3 * 3_600_000);
    assert.equal(parseStaleAfterMs("2.5"), 9_000_000);
    assert.throws(() => parseStaleAfterMs("2.4"), /at least 2.5/);
    assert.throws(() => parseStaleAfterMs("0"));
    assert.throws(() => parseStaleAfterMs("abc"));
  });

  it("parses clusters and defaults expect_locked to false", () => {
    const [c] = parseClusters(JSON.stringify([entry]));
    assert.equal(c.expectLocked, false);
    assert.equal(c.name, "test valkey");
  });

  it("has no standing addresses unless configured", () => {
    assert.deepEqual(parseClusters(JSON.stringify([entry]))[0].standingIps, []);
    assert.deepEqual(parseClusters(JSON.stringify([{ ...entry, standing_ips: [] }]))[0].standingIps, []);
  });

  it("reads standing addresses from standing_ips or standingIps", () => {
    const ips = ["10.114.0.5", "10.114.0.6/32"];
    assert.deepEqual(parseClusters(JSON.stringify([{ ...entry, standing_ips: ips }]))[0].standingIps, ips);
    assert.deepEqual(parseClusters(JSON.stringify([{ ...entry, standingIps: ips }]))[0].standingIps, ips);
    assert.throws(() => parseClusters(JSON.stringify([{ ...entry, standing_ips: ips, standingIps: ips }])), /not both/);
  });

  it("rejects bad standing addresses without echoing them", () => {
    const bad = (standing_ips) => parseClusters(JSON.stringify([{ ...entry, standing_ips }]));
    assert.throws(() => bad("10.114.0.5"), /array of strings/);
    assert.throws(() => bad([5]), /standing_ips\[0\]/);
    assert.throws(() => bad(["10.114.0.0/24"]), /standing_ips\[0\]/);
    assert.throws(() => bad(["not-an-ip"]), /single IPv4/);
    assert.throws(() => bad(["10.114.0.5", "10.114.0.5/32"]), /standing_ips\[1\] is listed twice/);
    assert.throws(() => bad(["10.0.0.1", "10.0.0.2", "10.0.0.3", "10.0.0.4", "10.0.0.5", "10.0.0.6"]), /at most 5/);
    for (const value of ["10.114.0.0/24", "not-an-ip"]) {
      try {
        bad([value]);
      } catch (error) {
        assert.ok(!error.message.includes(value), "the message must not carry the value");
      }
    }
  });

  it("rejects malformed lists", () => {
    assert.throws(() => parseClusters("nope"));
    assert.throws(() => parseClusters("[]"));
    assert.throws(() => parseClusters(JSON.stringify([{ ...entry, cluster_id: "x" }])));
    assert.throws(() => parseClusters(JSON.stringify([{ ...entry, environment: "dev" }])));
    assert.throws(() => parseClusters(JSON.stringify([entry, entry])));
  });

  it("keeps only the clusters of the run's environment", () => {
    const prod = { ...entry, environment: "prod", cluster_id: "5e9b6eb7-25fc-4e29-9ebb-ad343b161918" };
    const clusters = parseClusters(JSON.stringify([entry, prod]));
    assert.deepEqual(clustersForEnvironment(clusters, "prod").map((c) => c.environment), ["prod"]);
    assert.equal(clustersForEnvironment(clusters, "test").length, 1);
  });

  it("requires a known environment", () => {
    assert.equal(parseEnvironment(" prod "), "prod");
    assert.throws(() => parseEnvironment(undefined), /test or prod/);
    assert.throws(() => parseEnvironment("dev"));
  });
});
