import { appendFileSync } from "node:fs";
import { createDigitalOceanApi, createGithubIssues } from "./adapters.mjs";
import { clustersForEnvironment, parseClusters, parseEnvironment, parseMode, parseStaleAfterMs, parseStandingIps, normalizeAddress, withStandingIps } from "./config.mjs";
import { LABEL } from "./report.mjs";
import { sweepAll } from "./run.mjs";

const env = process.env;
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

function summary(text) {
  if (env.GITHUB_STEP_SUMMARY) appendFileSync(env.GITHUB_STEP_SUMMARY, `${text}\n`);
}

function skip(message) {
  console.log(`::notice::${message}`);
  summary(`Skipped: ${message}`);
}

async function main() {
  // Safe to merge before the token exists: nothing runs and the job succeeds.
  if (!env.DIGITALOCEAN_DB_ACCESS_TOKEN) {
    return skip("DIGITALOCEAN_DB_ACCESS_TOKEN is not set in the environment, so the sweeper has nothing to do yet.");
  }
  if (!env.DB_ACCESS_CLUSTERS) {
    return skip("DB_ACCESS_CLUSTERS is not set, so there are no clusters to check yet.");
  }

  const mode = parseMode(env.DB_ACCESS_SWEEPER_MODE);
  const environment = parseEnvironment(env.DB_ACCESS_ENVIRONMENT);
  // Optional secret: absent means no standing addresses (the app rule is expected). Never printed.
  const listed = parseClusters(env.DB_ACCESS_CLUSTERS);
  const standing = parseStandingIps(env.DB_ACCESS_STANDING_IPS, listed);
  // In GitHub Actions, ask the runner to hide each address (and its /32 form) in logs before anything
  // is swept. Masking is exact-match only: the sweeper itself never prints an address. Elsewhere the
  // mask command would print the address, so it is skipped.
  for (const addresses of env.GITHUB_ACTIONS === "true" ? standing.values() : []) {
    for (const address of addresses) {
      const bare = normalizeAddress(address);
      console.log(`::add-mask::${bare}`);
      console.log(`::add-mask::${bare}/32`);
    }
  }
  const clusters = clustersForEnvironment(withStandingIps(listed, standing), environment);
  if (clusters.length === 0) {
    return skip(`DB_ACCESS_CLUSTERS lists no ${environment} clusters, so there is nothing to check yet.`);
  }
  const staleAfterMs = parseStaleAfterMs(env.DB_ACCESS_STALE_AFTER_HOURS);

  const { results, failures } = await sweepAll({
    clusters,
    mode,
    now: Date.now(),
    staleAfterMs,
    api: createDigitalOceanApi({ token: env.DIGITALOCEAN_DB_ACCESS_TOKEN, sleep }),
    issues: createGithubIssues({ token: env.GITHUB_TOKEN, repository: env.GITHUB_REPOSITORY, label: LABEL, sleep }),
    sleep,
    jitter: () => Math.floor(Math.random() * 1000),
    log: (line) => console.log(line),
  });

  summary(`Sweeper environment: ${environment}. Mode: ${mode}. Clusters checked: ${results.length}. Failures: ${failures.length}.`);
  if (failures.length > 0) {
    for (const f of failures) console.log(`::error::${f.cluster}: ${f.message}`);
    process.exitCode = 1;
  }
}

main().catch((error) => {
  console.log(`::error::${error instanceof Error ? error.message : String(error)}`);
  process.exitCode = 1;
});
