// Network adapters: the DigitalOcean database firewall API and GitHub issues.
// Tokens are only ever placed in the Authorization header, never in messages.

const DO_API = "https://api.digitalocean.com/v2";
const GITHUB_API = "https://api.github.com";
const MAX_PAGES = 50;
const RETRYABLE = new Set([429, 500, 502, 503, 504]);

async function request(fetchImpl, url, init, { sleep, attempts = 3 }) {
  for (let attempt = 1; ; attempt += 1) {
    const response = await fetchImpl(url, init);
    if (response.ok || !RETRYABLE.has(response.status) || attempt === attempts) return response;
    await sleep(1000 * attempt);
  }
}

export function createDigitalOceanApi({ token, fetchImpl = fetch, sleep }) {
  const headers = { Authorization: `Bearer ${token}`, "Content-Type": "application/json" };
  const url = (id) => `${DO_API}/databases/${id}/firewall`;
  return {
    async getRules(clusterId) {
      const res = await request(fetchImpl, url(clusterId), { headers }, { sleep });
      if (res.status === 404) {
        throw new Error(
          "cluster not found (HTTP 404): the DB_ACCESS_CLUSTERS list is out of date. Refresh it from the stack's Terraform outputs.",
        );
      }
      if (!res.ok) throw new Error(`reading trusted sources failed with HTTP ${res.status}`);
      const data = await res.json();
      return Array.isArray(data.rules) ? data.rules : [];
    },
    async putRules(clusterId, rules) {
      if (rules.length === 0) throw new Error("refusing to write an empty rule list");
      const res = await request(
        fetchImpl,
        url(clusterId),
        { method: "PUT", headers, body: JSON.stringify({ rules }) },
        { sleep, attempts: 1 },
      );
      if (!res.ok) throw new Error(`writing trusted sources failed with HTTP ${res.status}`);
    },
  };
}

export function createGithubIssues({ token, repository, label, fetchImpl = fetch, sleep }) {
  const headers = {
    Authorization: `Bearer ${token}`,
    Accept: "application/vnd.github+json",
    "X-GitHub-Api-Version": "2022-11-28",
    "Content-Type": "application/json",
  };
  const base = `${GITHUB_API}/repos/${repository}/issues`;

  async function call(path, init = {}) {
    const res = await request(fetchImpl, `${base}${path}`, { headers, ...init }, { sleep });
    if (!res.ok) throw new Error(`GitHub issues request failed with HTTP ${res.status}`);
    return res.json();
  }
  const patch = (number, fields) => call(`/${number}`, { method: "PATCH", body: JSON.stringify(fields) });

  // Pages to the end; a runaway list fails loudly instead of being cut short.
  async function allPages(path) {
    const all = [];
    for (let page = 1; page <= MAX_PAGES; page += 1) {
      const batch = await call(`${path}${path.includes("?") ? "&" : "?"}per_page=100&page=${page}`);
      all.push(...batch);
      if (batch.length < 100) return all;
    }
    throw new Error(`more than ${MAX_PAGES} pages of results; refusing to continue with partial data`);
  }
  const labelled = async () => (await allPages(`?labels=${encodeURIComponent(label)}&state=all`)).filter((i) => !i.pull_request);
  const shape = (i) => (i ? { number: i.number, state: i.state, body: i.body ?? "", title: i.title } : null);

  return {
    findByMarker: async (marker) => shape((await labelled()).find((i) => (i.body ?? "").includes(marker))),
    findByTitle: async (title) => shape((await labelled()).find((i) => i.title === title)),
    create: async (title, body) => shape(await call("", { method: "POST", body: JSON.stringify({ title, body, labels: [label] }) })),
    update: (number, body) => patch(number, { body }),
    close: (number) => patch(number, { state: "closed", state_reason: "completed" }),
    reopen: (number) => patch(number, { state: "open" }),
    comment: (number, body) => call(`/${number}/comments`, { method: "POST", body: JSON.stringify({ body }) }),
    listComments: async (number) => (await allPages(`/${number}/comments`)).map((c) => c.body ?? ""),
  };
}
