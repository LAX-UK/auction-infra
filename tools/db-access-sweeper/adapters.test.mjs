import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { createDigitalOceanApi } from "./adapters.mjs";

const json = (status, body) => new Response(JSON.stringify(body), { status });

describe("digitalocean api adapter", () => {
  it("reads rules and sends the token only in the header", async () => {
    const calls = [];
    const api = createDigitalOceanApi({
      token: "secret-token",
      sleep: async () => {},
      fetchImpl: async (url, init) => {
        calls.push({ url, init });
        return json(200, { rules: [{ uuid: "a", type: "app", value: "x" }] });
      },
    });
    assert.equal((await api.getRules("cid")).length, 1);
    assert.equal(calls[0].url, "https://api.digitalocean.com/v2/databases/cid/firewall");
    assert.ok(!calls[0].url.includes("secret-token"));
  });

  it("refuses to PUT an empty list without calling the API", async () => {
    let called = false;
    const api = createDigitalOceanApi({ token: "t", sleep: async () => {}, fetchImpl: async () => ((called = true), json(200, {})) });
    await assert.rejects(api.putRules("cid", []), /empty/);
    assert.equal(called, false);
  });

  it("errors without leaking the token and retries reads on 503", async () => {
    let n = 0;
    const api = createDigitalOceanApi({
      token: "secret-token",
      sleep: async () => {},
      fetchImpl: async () => ((n += 1), json(503, {})),
    });
    await assert.rejects(api.getRules("cid"), (e) => !e.message.includes("secret-token") && /503/.test(e.message));
    assert.equal(n, 3);
  });
});

describe("adapter failure and paging", () => {
  it("explains a 404 as an out-of-date cluster list", async () => {
    const api = createDigitalOceanApi({ token: "t", sleep: async () => {}, fetchImpl: async () => json(404, {}) });
    await assert.rejects(api.getRules("cid"), /out of date/);
  });

  it("pages comments to the end and fails loudly when it never ends", async () => {
    const { createGithubIssues } = await import("./adapters.mjs");
    const make = (pages) => {
      let n = 0;
      return createGithubIssues({
        token: "t", repository: "o/r", label: "db-access", sleep: async () => {},
        fetchImpl: async () => json(200, Array.from({ length: n++ < pages ? 100 : 3 }, () => ({ body: "c" }))),
      });
    };
    assert.equal((await make(12).listComments(1)).length, 1203);
    await assert.rejects(make(1000).listComments(1), /partial data/);
  });
});
