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
