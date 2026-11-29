import assert from "node:assert/strict";
import { afterEach, beforeEach, describe, it } from "node:test";
import worker from "./maintenance.js";

const realFetch = globalThis.fetch;

function request(ip, { accept = "text/html", url = "https://lax.bid/" } = {}) {
  const headers = new Headers({ accept });
  if (ip !== undefined) headers.set("cf-connecting-ip", ip);
  return new Request(url, { headers });
}

function stubOrigin() {
  const forwarded = [];
  globalThis.fetch = async (req) => {
    forwarded.push(req);
    return new Response("origin");
  };
  return forwarded;
}

describe("maintenance page", () => {
  beforeEach(() => {
    globalThis.fetch = realFetch;
  });
  afterEach(() => {
    globalThis.fetch = realFetch;
  });

  it("serves a branded 503 to visitors outside the allow-list", async () => {
    const forwarded = stubOrigin();
    const response = await worker.fetch(request("203.0.113.9"), { ALLOWED_IPS: "198.51.100.7" });
    assert.equal(response.status, 503);
    assert.equal(response.headers.get("retry-after"), "1800");
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.equal(response.headers.get("x-lax-maintenance"), "1");
    assert.match(response.headers.get("content-type"), /text\/html/);
    assert.match(await response.text(), /planned maintenance/);
    assert.equal(forwarded.length, 0);
  });

  it("answers API clients with JSON", async () => {
    stubOrigin();
    const response = await worker.fetch(
      request("203.0.113.9", { accept: "application/json", url: "https://api.lax.bid/sales" }),
      { ALLOWED_IPS: "" },
    );
    assert.equal(response.status, 503);
    assert.deepEqual(await response.json(), {
      error: "maintenance",
      message: "LAX is offline for planned maintenance.",
    });
  });

  it("passes allow-listed staff through to the origin", async () => {
    const forwarded = stubOrigin();
    const response = await worker.fetch(request("198.51.100.7"), {
      ALLOWED_IPS: " 192.0.2.1 , 198.51.100.7 ",
    });
    assert.equal(await response.text(), "origin");
    assert.equal(forwarded.length, 1);
  });

  it("matches IPv4 and IPv6 CIDR ranges", async () => {
    stubOrigin();
    const env = { ALLOWED_IPS: "198.51.100.0/24,2001:db8:abcd::/48" };
    assert.equal((await worker.fetch(request("198.51.100.250"), env)).status, 200);
    assert.equal((await worker.fetch(request("198.51.101.1"), env)).status, 503);
    assert.equal((await worker.fetch(request("2001:db8:abcd:12::1"), env)).status, 200);
    assert.equal((await worker.fetch(request("2001:db8:abce::1"), env)).status, 503);
  });

  it("fails closed without a client address or with malformed entries", async () => {
    const forwarded = stubOrigin();
    assert.equal((await worker.fetch(request(undefined), { ALLOWED_IPS: "0.0.0.0/0" })).status, 503);
    assert.equal(
      (await worker.fetch(request("198.51.100.7"), { ALLOWED_IPS: "198.51.100.7/33,not-an-ip" }))
        .status,
      503,
    );
    assert.equal(forwarded.length, 0);
  });

  it("does not let an IPv4 range match an IPv6 client", async () => {
    stubOrigin();
    const response = await worker.fetch(request("::"), { ALLOWED_IPS: "0.0.0.0/0" });
    assert.equal(response.status, 503);
  });

  it("links bidders to the live LAX Auctions site", async () => {
    const response = await worker.fetch(request("203.0.113.9"), { ALLOWED_IPS: "" });
    const html = await response.text();
    assert.match(html, /href="https:\/\/auctions\.lax\.bid"/);
    assert.match(html, /Go to LAX Auctions/);
    assert.match(html, /Bidding on LAX Auctions continues at auctions\.lax\.bid\./);
  });

  it("states the return time only when it is a valid HH:MM", async () => {
    const withTime = await worker.fetch(request("203.0.113.9"), { ALLOWED_IPS: "", BACK_BY: "07:00" });
    assert.match(await withTime.text(), /will be back by 07:00 GMT\./);
    for (const BACK_BY of [undefined, "", "soon", "<script>"]) {
      const response = await worker.fetch(request("203.0.113.9"), { ALLOWED_IPS: "", BACK_BY });
      const html = await response.text();
      assert.match(html, /will be back shortly\./);
      assert.doesNotMatch(html, /<script>/);
    }
  });
});
