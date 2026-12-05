// Parses the cluster list from configuration. Cluster and app ids come from
// the Terraform outputs (postgres_cluster_id, redis_cluster_id, app_id) and are
// stored in the DB_ACCESS_CLUSTERS repository variable; nothing is hard-coded here.

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ENVIRONMENTS = new Set(["test", "prod"]);
const ENGINES = new Set(["postgres", "valkey"]);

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
