# Database access: sweeper and `scripts/db-access`

Short operating notes for the design in `docs/design/database-trusted-sources.md`. The full runbook with verification results comes later. Nothing here changes a cluster until the token exists and an owner switches a mode on.

## Configuration

| Name | Kind | Purpose |
|---|---|---|
| `DIGITALOCEAN_DB_ACCESS_TOKEN` | secret of this repo | Narrow token (database read and update). Created by the owner. |
| `DB_ACCESS_CLUSTERS` | repository variable | JSON list of clusters, copied from the Terraform outputs `postgres_cluster_id`, `redis_cluster_id` and `app_id` |
| `DB_ACCESS_SWEEPER_MODE` | repository variable | Empty or `report` (default): issues only. `enforce`: also removes stale address rules |
| `DB_ACCESS_STALE_AFTER_HOURS` | repository variable | Optional, default 3 |

`DB_ACCESS_CLUSTERS` format. `expect_locked` is turned on per cluster once that cluster is locked to the app:

```json
[
  {"name": "lax-test-redis", "environment": "test", "engine": "valkey",
   "cluster_id": "<postgres_cluster_id or redis_cluster_id output>",
   "app_id": "<app_id output>", "expect_locked": false}
]
```

## Sweeper

`.github/workflows/database-access-sweeper.yml` runs every 30 minutes (and by hand).

- Without the token secret, or without `DB_ACCESS_CLUSTERS`, it prints a notice and succeeds.
- Each cluster gets one issue labelled `db-access`, kept up to date and closed when the cluster is clean. Prod address rules are also recorded once each on a rolling "Prod database access log" issue.
- Report mode never writes to a cluster. Enforce mode removes address rules older than the limit by rule id, restores a missing app rule, never writes an empty list, and verifies each write by re-reading. A cluster with no rules at all is only reported.
- Cost: about 1,440 Actions minutes a month once running.

Switch to enforce on one environment's schedule only after a clean week of report mode: set `DB_ACCESS_SWEEPER_MODE` to `enforce`. Set it back to `report` (or delete it) to stop removals.

## `scripts/db-access`

Needs `doctl`, `jq` and `curl`. Save the same JSON as `DB_ACCESS_CLUSTERS` to `~/.config/lax-db-access/clusters.json`.

```
scripts/db-access status test
scripts/db-access open test valkey --reason "check queue"
scripts/db-access close test valkey
scripts/db-access open prod postgres --reason "<why>" --owner-approved
scripts/db-access break-glass test --restore-app
scripts/db-access break-glass test --open --confirm-open-all
```

- Every action prints what it will do and asks first; `--yes` skips the question. Tokens are never printed.
- Prod needs `--reason` and `--owner-approved` (the owner approved it beforehand). Openings are recorded on the prod access issue.
- `close` never empties the rule list. `break-glass --restore-app` re-adds the app rule. `--open` removes every rule (back to the unlocked state); use it only if the cause is unclear, raise a P0 issue and re-lock afterwards.
- An opened rule is removed by the sweeper after 3 hours if you forget it.
