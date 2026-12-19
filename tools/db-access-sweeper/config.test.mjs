import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { clustersForEnvironment, parseClusters, parseEnvironment, parseMode, parseStaleAfterMs, parseStandingIps, withStandingIps } from "./config.mjs";
import { isPrivateAddress, normalizeAddress } from "./address.mjs";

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

  const cid = entry.cluster_id;
  const listed = () => parseClusters(JSON.stringify([entry]));
  const standing = (value) => parseStandingIps(JSON.stringify(value), listed());

  it("has no standing addresses unless the secret configures them", () => {
    assert.deepEqual(listed()[0].standingIps, []);
    for (const absent of [undefined, null, "", "  "]) assert.equal(parseStandingIps(absent, listed()).size, 0);
    assert.deepEqual(withStandingIps(listed(), standing({}))[0].standingIps, []);
  });

  it("refuses standing addresses in DB_ACCESS_CLUSTERS, which is readable in plain text", () => {
    assert.throws(() => parseClusters(JSON.stringify([{ ...entry, standing_ips: ["10.114.0.5"] }])), /DB_ACCESS_STANDING_IPS/);
    assert.throws(() => parseClusters(JSON.stringify([{ ...entry, standingIps: [] }])), /DB_ACCESS_STANDING_IPS/);
  });

  it("reads standing addresses by cluster id from DB_ACCESS_STANDING_IPS", () => {
    const ips = ["10.114.0.5", "172.20.0.6/32", "192.168.1.7"];
    const [c] = withStandingIps(listed(), standing({ [cid.toUpperCase()]: ips }));
    assert.deepEqual(c.standingIps, ips);
  });

  it("rejects a bad secret without echoing any of it", () => {
    const bad = (value) => () => standing(value);
    assert.throws(() => parseStandingIps("{nope", listed()), /not valid JSON/);
    assert.throws(bad([]), /JSON object keyed by cluster id/);
    assert.throws(bad({ nope: [] }), /key #1 must be a cluster id/);
    assert.throws(bad({ "11111111-1111-1111-1111-111111111111": [] }), /key #1 is not a cluster/);
    assert.throws(bad({ [cid]: "10.114.0.5" }), /array of strings/);
    assert.throws(bad({ [cid]: [5] }), /key #1\[0\]/);
    assert.throws(bad({ [cid]: ["10.114.0.0/24"] }), /key #1\[0\] must be a single IPv4/);
    assert.throws(bad({ [cid]: ["10.114.0.5", "10.114.0.5/32"] }), /key #1\[1\] is listed twice/);
    assert.throws(bad({ [cid]: ["10.0.0.1", "10.0.0.2", "10.0.0.3", "10.0.0.4", "10.0.0.5", "10.0.0.6"] }), /at most 5/);
    for (const value of ["10.114.0.0/24", "not-an-ip", "198.51.100.7", "172.32.0.1", "100.64.0.1", "169.254.1.1"]) {
      assert.throws(bad({ [cid]: [value] }), /key #1\[0\]/);
      try {
        standing({ [cid]: [value] });
      } catch (error) {
        assert.ok(!error.message.includes(value), "the message must not carry the value");
      }
    }
    try {
      parseStandingIps('{"secret-ish-not-json', listed());
    } catch (error) {
      assert.ok(!error.message.includes("secret-ish"), "a parse error must not echo the input");
    }
  });

  it("accepts private addresses only, in all three RFC1918 ranges", () => {
    for (const ok of ["10.0.0.1", "10.255.255.254/32", "172.16.0.1", "172.31.255.1", "192.168.0.1"]) assert.equal(isPrivateAddress(ok), true, ok);
    for (const no of ["172.15.0.1", "172.32.0.1", "192.169.0.1", "11.0.0.1", "8.8.8.8", "100.64.0.1", "127.0.0.1", "not-an-ip", "10.0.0.0/24"]) assert.equal(isPrivateAddress(no), false, no);
  });

  it("has one normalisation: an address and the address with /32 are the same", () => {
    assert.equal(normalizeAddress("10.114.0.5/32"), "10.114.0.5");
    assert.equal(normalizeAddress(" 10.114.0.5 "), "10.114.0.5");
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
