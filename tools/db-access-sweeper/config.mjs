import { IPV4, isPrivateAddress, normalizeAddress } from "./address.mjs";

// Parses the cluster list from configuration. Cluster and app ids come from
// the Terraform outputs (postgres_cluster_id, redis_cluster_id, app_id) and are
// stored in the DB_ACCESS_CLUSTERS repository variable; nothing is hard-coded here.
// The standing egress addresses are NOT in that variable (it is readable in plain text): they come
// from the secret DB_ACCESS_STANDING_IPS, parsed by parseStandingIps below. Error messages name
// positions and never echo a configured value.

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ENVIRONMENTS = new Set(["test", "prod"]);
const ENGINES = new Set(["postgres", "valkey"]);

export { normalizeAddress };
export const MAX_STANDING_IPS = 5;

export const DEFAULT_STALE_AFTER_HOURS = 3;
// Door-opening jobs are capped at 150 minutes, so a limit below this would sweep a live job's rule.
export const MIN_STALE_AFTER_HOURS = 2.5;

export function parseMode(value) {
  const mode = (value ?? "").trim().toLowerCase();
  if (mode === "" || mode === "report") return "report";
  if (mode === "enforce") return "enforce";
  throw new Error(`DB_ACCESS_SWEEPER_MODE must be "report" or "enforce", got "${value}"`);
}

export function parseStaleAfterMs(hours) {
  if (hours === undefined || hours === null || String(hours).trim() === "") {
    return DEFAULT_STALE_AFTER_HOURS * 3_600_000;
  }
  const parsed = Number(hours);
  if (!Number.isFinite(parsed) || parsed <= 0) {
    throw new Error("DB_ACCESS_STALE_AFTER_HOURS must be a number");
  }
  if (parsed < MIN_STALE_AFTER_HOURS) {
    throw new Error(
      `DB_ACCESS_STALE_AFTER_HOURS must be at least ${MIN_STALE_AFTER_HOURS} (jobs that open a door run for up to 150 minutes)`,
    );
  }
  return parsed * 3_600_000;
}

/**
 * DB_ACCESS_STANDING_IPS: a JSON object keyed by cluster id, each value an array of the app's VPC
 * egress private addresses (at most 5 single RFC1918 IPv4 addresses, "x.x.x.x" or "x.x.x.x/32", no
 * duplicates). Absent or blank means no standing addresses (the app rule is expected). A key that is a
 * valid id but not a listed cluster is skipped with a warning naming its position. Returns a Map
 * of lower-case cluster id to the addresses as configured. Errors name the key's position and the
 * address's position, never a value (cluster ids are checked, not echoed).
 */
export function parseStandingIps(json, clusters = [], warn = (line) => console.log(line)) {
  if (json === undefined || json === null || String(json).trim() === "") return new Map();
  let raw;
  try {
    raw = JSON.parse(json);
  } catch {
    throw new Error("DB_ACCESS_STANDING_IPS is not valid JSON");
  }
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) {
    throw new Error("DB_ACCESS_STANDING_IPS must be a JSON object keyed by cluster id");
  }
  const known = new Set(clusters.map((c) => c.clusterId));
  const result = new Map();
  Object.entries(raw).forEach(([key, list], k) => {
    const where = `DB_ACCESS_STANDING_IPS key #${k + 1}`;
    if (!UUID.test(key)) throw new Error(`${where} must be a cluster id (UUID)`);
    const clusterId = key.toLowerCase();
    if (!known.has(clusterId)) {
      // A key for a cluster that is not listed (removed, or another stack's) must not stop the sweep.
      warn(`::warning::${where} is not a cluster in DB_ACCESS_CLUSTERS and is skipped`);
      return;
    }
    if (result.has(clusterId)) throw new Error(`${where} is listed twice`);
    if (!Array.isArray(list)) throw new Error(`${where} must hold an array of strings`);
    if (list.length > MAX_STANDING_IPS) throw new Error(`${where} holds at most ${MAX_STANDING_IPS} addresses`);
    const seen = new Set();
    const addresses = list.map((value, i) => {
      if (typeof value !== "string" || !IPV4.test(value.trim())) {
        throw new Error(`${where}[${i}] must be a single IPv4 address (x.x.x.x or x.x.x.x/32)`);
      }
      if (!isPrivateAddress(value)) throw new Error(`${where}[${i}] must be a private address (10/8, 172.16/12 or 192.168/16)`);
      const address = normalizeAddress(value);
      if (seen.has(address)) throw new Error(`${where}[${i}] is listed twice`);
      seen.add(address);
      return value.trim();
    });
    result.set(clusterId, addresses);
  });
  return result;
}

/** The clusters with their standing addresses (empty when the secret has none for them). */
export function withStandingIps(clusters, standing) {
  return clusters.map((cluster) => ({ ...cluster, standingIps: standing.get(cluster.clusterId) ?? [] }));
}

export function parseClusters(json) {
  let raw;
  try {
    raw = JSON.parse(json);
  } catch {
    throw new Error("DB_ACCESS_CLUSTERS is not valid JSON");
  }
  if (!Array.isArray(raw) || raw.length === 0) {
    throw new Error("DB_ACCESS_CLUSTERS must be a non-empty JSON array");
  }
  const seen = new Set();
  return raw.map((entry, index) => {
    const where = `DB_ACCESS_CLUSTERS[${index}]`;
    if (typeof entry !== "object" || entry === null) throw new Error(`${where} must be an object`);
    if (entry.standing_ips !== undefined || entry.standingIps !== undefined) {
      throw new Error(`${where} must not carry standing addresses: move them to the secret DB_ACCESS_STANDING_IPS`);
    }
    const { environment, engine, cluster_id: clusterId, app_id: appId } = entry;
    if (!ENVIRONMENTS.has(environment)) throw new Error(`${where}.environment must be test or prod`);
    if (!ENGINES.has(engine)) throw new Error(`${where}.engine must be postgres or valkey`);
    if (!UUID.test(clusterId ?? "")) throw new Error(`${where}.cluster_id must be a UUID`);
    if (!UUID.test(appId ?? "")) throw new Error(`${where}.app_id must be a UUID`);
    if (seen.has(clusterId)) throw new Error(`${where}.cluster_id is listed twice`);
    seen.add(clusterId);
    return {
      name: typeof entry.name === "string" && entry.name !== "" ? entry.name : `${environment} ${engine}`,
      environment,
      engine,
      clusterId: clusterId.toLowerCase(),
      appId: appId.toLowerCase(),
      expectLocked: entry.expect_locked === true,
      standingIps: [],
    };
  });
}

export function parseEnvironment(value) {
  const environment = (value ?? "").trim();
  if (!ENVIRONMENTS.has(environment)) {
    throw new Error(`DB_ACCESS_ENVIRONMENT must be test or prod, got "${value ?? ""}"`);
  }
  return environment;
}

// Each environment holds its own token, so a run only touches its own clusters.
export function clustersForEnvironment(clusters, environment) {
  return clusters.filter((cluster) => cluster.environment === environment);
}
