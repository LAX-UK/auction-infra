// In-memory fakes for the DigitalOcean API and the issue tracker.
export function fakeApi(initial, { dropWrites = 0 } = {}) {
  let rules = initial.map((r) => ({ ...r }));
  let seq = 100;
  const state = { writes: [], dropped: dropWrites };
  return {
    state,
    get rules() {
      return rules;
    },
    async getRules() {
      return rules.map((r) => ({ ...r }));
    },
    async putRules(_id, next) {
      if (next.length === 0) throw new Error("refusing to write an empty rule list");
      state.writes.push(next);
      if (state.dropped > 0) {
        state.dropped -= 1;
        return;
      }
      // Only a rule sent with its uuid keeps its identity and creation time;
      // one sent without is stored as new. The real API is not assumed to match
      // by type and value (to verify at T2).
      rules = next.map((n) => {
        const old = n.uuid ? rules.find((r) => r.uuid === n.uuid) : undefined;
        return old ?? { type: n.type, value: n.value, uuid: `new-${(seq += 1)}`, created_at: "2026-12-04T12:00:00Z" };
      });
    },
  };
}

export function fakeIssues(seed = []) {
  let n = 0;
  const list = seed.map((i) => ({ comments: [], ...i }));
  const byNumber = (number) => list.find((i) => i.number === number);
  return {
    list,
    async findByMarker(m) {
      return list.find((i) => i.body.includes(m)) ?? null;
    },
    async findByTitle(t) {
      return list.find((i) => i.title === t) ?? null;
    },
    async create(title, body) {
      const issue = { number: (n += 1), title, body, state: "open", comments: [] };
      list.push(issue);
      return issue;
    },
    async update(number, body) {
      byNumber(number).body = body;
    },
    async close(number) {
      byNumber(number).state = "closed";
    },
    async reopen(number) {
      byNumber(number).state = "open";
    },
    async comment(number, body) {
      byNumber(number).comments.push(body);
    },
    async listComments(number) {
      return byNumber(number).comments;
    },
  };
}

export const CLUSTER = {
  name: "lax-test-postgres",
  environment: "test",
  engine: "postgres",
  clusterId: "450dec24-6876-497d-84fc-03448317ab8a",
  appId: "d8f9fadc-e218-4ab7-a30b-021ce9a36930",
  expectLocked: true,
};
export const NOW = Date.parse("2026-12-04T12:00:00Z");
export const HOUR = 3_600_000;
export const appRule = { uuid: "u-app", type: "app", value: CLUSTER.appId, created_at: "2026-11-01T00:00:00Z" };
export const addr = (uuid, value, createdAt) => ({ uuid, type: "ip_addr", value, created_at: createdAt });
