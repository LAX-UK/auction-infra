// Cloudflare Worker that takes the LAX production hosts offline for a planned maintenance window.
//
// Requests from the staff allow-list (ALLOWED_IPS: comma-separated IPv4/IPv6 addresses or CIDR
// ranges) reach the origin unchanged, so staff can smoke-test before the site reopens. Everyone
// else gets a 503: a branded page for browsers, JSON for API and WebSocket clients.
//
// The hosts it is routed on never include auctions.lax.bid: the live LAX Auctions sale stays up,
// and the page links bidders there.
//
// It fails closed: never call `ctx.passThroughOnException()`, which would let public traffic reach
// the origin mid-migration if the Worker throws. Only the default export is allowed; Workers treat
// named exports as entrypoints.

const RETRY_AFTER_SECONDS = "1800";
const MAINTENANCE_HEADER = "x-lax-maintenance";
const AUCTIONS_URL = "https://auctions.lax.bid";
const BACK_BY_PATTERN = /^\d{2}:\d{2}$/;

function parseIpv4(text) {
  const parts = text.split(".");
  if (parts.length !== 4) return null;
  let value = 0n;
  for (const part of parts) {
    if (!/^\d{1,3}$/.test(part)) return null;
    const octet = Number(part);
    if (octet > 255) return null;
    value = (value << 8n) | BigInt(octet);
  }
  return { value, bits: 32 };
}

function parseIpv6(text) {
  const halves = text.toLowerCase().split("::");
  if (halves.length > 2) return null;
  const head = halves[0] ? halves[0].split(":") : [];
  const tail = halves.length === 2 && halves[1] ? halves[1].split(":") : [];
  const missing = 8 - head.length - tail.length;
  if (halves.length === 1 ? missing !== 0 : missing < 1) return null;
  const groups = [...head, ...Array(halves.length === 2 ? missing : 0).fill("0"), ...tail];
  let value = 0n;
  for (const group of groups) {
    if (!/^[0-9a-f]{1,4}$/.test(group)) return null;
    value = (value << 16n) | BigInt(Number.parseInt(group, 16));
  }
  return { value, bits: 128 };
}

function parseAddress(text) {
  return text.includes(":") ? parseIpv6(text) : parseIpv4(text);
}

/** Parsed allow-list entries; malformed entries are dropped so they can never match. */
function parseAllowList(raw) {
  return (raw ?? "")
    .split(",")
    .map((entry) => entry.trim())
    .filter(Boolean)
    .map((entry) => {
      const [address, prefixText] = entry.split("/");
      const parsed = parseAddress(address);
      if (!parsed) return null;
      const prefix = prefixText === undefined ? parsed.bits : Number(prefixText);
      if (!Number.isInteger(prefix) || prefix < 0 || prefix > parsed.bits) return null;
      return { ...parsed, prefix };
    })
    .filter(Boolean);
}

function isAllowed(clientIp, allowList) {
  const client = clientIp ? parseAddress(clientIp.trim()) : null;
  if (!client) return false;
  return allowList.some((range) => {
    if (range.bits !== client.bits) return false;
    const shift = BigInt(range.bits - range.prefix);
    return client.value >> shift === range.value >> shift;
  });
}

function wantsHtml(request) {
  return (request.headers.get("accept") ?? "").includes("text/html");
}

const PAGE_STYLE = `
  :root { color-scheme: light dark; --bg: #ffffff; --fg: #111827; --muted: #4b5563; --accent: #1e3a8a; --on-accent: #ffffff; }
  @media (prefers-color-scheme: dark) { :root { --bg: #0b0f19; --fg: #f3f4f6; --muted: #9ca3af; --accent: #93b4ff; --on-accent: #0b0f19; } }
  html, body { height: 100%; margin: 0; }
  body { display: grid; place-items: center; padding: 16px; background: var(--bg); color: var(--fg);
    font-family: Montserrat, Outfit, system-ui, -apple-system, "Segoe UI", sans-serif; }
  main { max-width: 32rem; text-align: center; }
  .mark { font-weight: 700; letter-spacing: 0.24em; font-size: 0.875rem; }
  h1 { font-size: 1.5rem; font-weight: 600; margin: 1.5rem 0 0.75rem; }
  p { color: var(--muted); line-height: 1.6; margin: 0 0 0.75rem; }
  .button { display: inline-block; margin-top: 0.75rem; padding: 0.75rem 1.5rem; border-radius: 0.5rem;
    background: var(--accent); color: var(--on-accent); font-weight: 600; text-decoration: none; }
  .button:focus-visible { outline: 2px solid var(--fg); outline-offset: 3px; }
`;

/** "07:00" becomes "back by 07:00 GMT"; anything else (including unset) becomes "back shortly". */
function backByPhrase(backBy) {
  const value = (backBy ?? "").trim();
  return BACK_BY_PATTERN.test(value) ? `back by ${value} GMT` : "back shortly";
}

function renderPage(backBy) {
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>LAX is updating</title>
<style>${PAGE_STYLE}</style>
</head>
<body>
<main>
  <div class="mark">LAX</div>
  <h1>We are making improvements</h1>
  <p>LAX is offline for planned maintenance and will be ${backByPhrase(backBy)}. Your bids, purchases and account are safe.</p>
  <p>Bidding on LAX Auctions continues at auctions.lax.bid.</p>
  <a class="button" href="${AUCTIONS_URL}">Go to LAX Auctions</a>
</main>
</body>
</html>`;
}

function maintenanceResponse(request, env) {
  const headers = {
    "cache-control": "no-store",
    "retry-after": RETRY_AFTER_SECONDS,
    [MAINTENANCE_HEADER]: "1",
  };
  if (wantsHtml(request)) {
    return new Response(renderPage(env.BACK_BY), {
      status: 503,
      headers: { ...headers, "content-type": "text/html; charset=utf-8" },
    });
  }
  return Response.json(
    { error: "maintenance", message: "LAX is offline for planned maintenance." },
    { status: 503, headers },
  );
}

export default {
  async fetch(request, env) {
    const allowList = parseAllowList(env.ALLOWED_IPS);
    if (isAllowed(request.headers.get("cf-connecting-ip"), allowList)) {
      return fetch(request);
    }
    return maintenanceResponse(request, env);
  },
};
