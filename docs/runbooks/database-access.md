# Database access: sweeper and `scripts/db-access`

Short operating notes for the design in `docs/design/database-trusted-sources.md`. The full runbook with verification results comes later. Nothing here changes a cluster until the token exists and an owner switches a mode on.

## Configuration

| Name | Kind | Purpose |
|---|---|---|
| `DIGITALOCEAN_DB_ACCESS_TOKEN` | secret of each GitHub environment (`test`, `prod`) | Narrow token (database read and update), one per environment. Created by the owner. A repository-level secret is not seen by the sweeper. |
| `DB_ACCESS_CLUSTERS` | repository variable | JSON list of clusters, copied from the Terraform outputs `postgres_cluster_id`, `redis_cluster_id` and `app_id` |
| `DB_ACCESS_STANDING_IPS` | secret of each GitHub environment (optional) | JSON object keyed by cluster id; each value is the app's VPC egress private addresses for that cluster (see below). Absent means no standing addresses: the app rule is expected |
| `DB_ACCESS_SWEEPER_MODE` | repository variable | Empty or `report` (default): issues only. `enforce`: also removes stale address rules |
| `DB_ACCESS_STALE_AFTER_HOURS` | repository variable | Optional, default 3, minimum 2.5 (door-opening jobs run for up to 150 minutes); a lower value fails the run |

`DB_ACCESS_CLUSTERS` format. `expect_locked` is turned on per cluster once that cluster is locked to the app:

```json
[
  {"name": "lax-test-redis", "environment": "test", "engine": "valkey",
   "cluster_id": "<postgres_cluster_id or redis_cluster_id output>",
   "app_id": "<app_id output>", "expect_locked": false}
]
```

`DB_ACCESS_STANDING_IPS` (secret, optional) holds the app's VPC egress private addresses, copied from the stack's `app_egress_ips`. It is a secret so the addresses are not readable in plain text; when it runs in GitHub Actions the sweeper also registers each address (and its `/32` form) for masking at the start of a run (elsewhere the mask command would itself print the address, so it is skipped), but masking matches exact text only and is a backstop, not the protection: the sweeper never prints an address. `DB_ACCESS_CLUSTERS` is a plain-text variable and is refused if it carries `standing_ips`. Format: a JSON object keyed by cluster id, each value an array of at most 5 single private IPv4 addresses (10/8, 172.16/12 or 192.168/16; `x.x.x.x` or `x.x.x.x/32`, no duplicates). A key that is a cluster id but is not listed in `DB_ACCESS_CLUSTERS` does not stop the sweep: it is skipped with a `::warning::` that names only its position (a key that is not a UUID is still an error). The sweeper reads only the keys of its own environment's clusters.

```json
{"<postgres_cluster_id>": ["<egress address>", "..."], "<redis_cluster_id>": ["<egress address>", "..."]}
```

When a cluster has standing addresses, its standing rules are those `ip_addr` rules instead of the `app` rule. They are never stale and never removed, a missing one is reported (by position, never by value) and restored in enforce mode, and an `app` rule is reported as unexpected but never removed. Without them nothing changes. The sweeper validates the secret (errors name a position, never a value) and never prints it: standing addresses are left out of the prod access log and out of issue text.

Fail safe: the sweeper never removes, and never counts as stale, an `ip_addr` rule in a private range (10/8, 172.16/12, 192.168/16) that is not a configured standing address. A rule may be a single address or a range such as `/20`; it counts as private only when the whole range sits inside one of those blocks, so `10.0.0.0/7` or `192.168.0.0/15` (which reach public addresses) are treated as ordinary address rules: a temporary door that is removed once stale (their value is still never printed when the address part is private). Such a private-range rule is reported as an unexpected private-range rule without its value and does not restore an `app` rule over it. So a firewall that already holds the egress rules is left alone when the secret is missing, stale or wrong. Keep the secret in step with `app_egress_ips`: update it after every change of the addresses, and after every test down/up or app recreation (together with `DB_ACCESS_CLUSTERS`).

### Keep `DB_ACCESS_CLUSTERS` current

The variable is copied by hand, so it goes stale. Refresh it from the stack's Terraform outputs (`postgres_cluster_id`, `redis_cluster_id`, `app_id`) after every test down/up and after any app recreation. A listed cluster that no longer exists makes the sweeper fail with "the DB_ACCESS_CLUSTERS list is out of date". Follow-up: read the ids from state inside the workflow.

## Sweeper

`.github/workflows/database-access-sweeper.yml` runs every 30 minutes (and by hand).

- It runs once per environment (`test`, `prod`); each run uses that environment's token and only checks the `DB_ACCESS_CLUSTERS` entries for that environment.
- Without the token secret in the environment, without `DB_ACCESS_CLUSTERS`, or with no entries for the environment, the run prints a notice and succeeds (prod has no token yet).
- Each cluster gets one issue labelled `db-access`, kept up to date and closed when the cluster is clean. Prod address rules are also recorded once each on a rolling "Prod database access log" issue.
- Report mode never writes to a cluster. Enforce mode removes address rules older than the limit by rule id, restores a missing app rule (or missing standing addresses; never an app rule over private-range rules it does not know), never writes an empty list, and verifies each write by re-reading. A cluster with no rules at all is only reported.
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
- `close` never empties the rule list. `break-glass --restore-app` re-adds the app rule (or the missing egress rules, see below). `--open` removes every rule (back to the unlocked state); use it only if the cause is unclear, raise a P0 issue and re-lock afterwards.
- `open` refuses a private address (10/8, 172.16/12, 192.168/16): the sweeper would keep it as an app egress rule, so it cannot be a temporary door.
- An opened rule is removed by the sweeper after 3 hours if you forget it.
- When the app uses the VPC, a single private host `ip_addr` rule (10/8, 172.16/12 or 192.168/16, bare or `/32`) counts as the standing app egress rule. `open` proceeds when the set holds the app rule or such a rule, and neither `open` nor `status` reads the app, so the narrow database token is enough. `status` hides the value of every private-address rule ("private address (taken as app egress; the sweeper keeps it)" or "private range (value not shown; the sweeper keeps it)") and never marks one stale. `break-glass --open` removes private-address rules last.
- `break-glass --restore-app` reads the app's egress addresses with `doctl apps get` using your own doctl context (the database token is not passed), so that context needs app read access. With no VPC or no egress addresses it adds the app rule as before. If the app cannot be read it always stops without changing anything (for example after `--open` emptied the list), because the app rule alone does not admit an app on the VPC. When the app is known not to be on the VPC, `--restore-app --app-rule` adds the app rule without reading the app. Addresses are never printed or posted to the issue; do not run the script with `bash -x`, which would print them.

## To verify at T2 (not assumed)

- GET shape of the trusted-source list and the `created_at` format.
- PUT with and without `uuid`: are the uuid and `created_at` of untouched rules preserved? The sweeper sends `uuid` for kept rules.
- `doctl databases firewalls append` and `remove` preserve the uuid and `created_at` of other rules.
- An `ip_addr` rule is stored as given (`x` or `x/32`).
- A duplicate append: rejected, ignored or duplicated.
- The custom-token scope names needed for GET and PUT.
- 403 and 404 responses are readable and the messages are clear.
- A PUT with an empty list is accepted (T7), which `break-glass --open` relies on.

## Break-glass notes

- `break-glass <env> --restore-app` skips clusters that have no rules (not restricted yet) and says so. Name the engine (`break-glass test valkey --restore-app`) or add `--include-unrestricted` to restrict one on purpose.
- `--open` removes address and other rules first and app rules last, so a failure part way never locks the app out.
- A failed read of the rule list stops the script; it is never treated as "no rule".

## Plan text retention (owner applies once)

The workflows store Terraform plan text under `<state-key>/plans/` in the private state bucket `lax-tf-state`. The bucket is created by hand with `doctl` (`terraform/BOOTSTRAP.md`, section 2) and is not managed by Terraform, so its retention rule is applied by hand too. Plans can mention cluster and app ids, so they expire after 30 days. State files (`<state-key>/terraform.tfstate`) are outside these prefixes and are not touched.

State keys with a plans prefix: `persistent-test`, `persistent-prod`, `ephemeral-test`, `ephemeral-prod`, `sentry-test`, `sentry-prod`.

The bucket has versioning on, so the rule also expires old versions of plan objects. Save as `plans-lifecycle.json`:

```json
{
  "Rules": [
    {
      "ID": "expire-plans-persistent-test",
      "Status": "Enabled",
      "Filter": {"Prefix": "persistent-test/plans/"},
      "Expiration": {"Days": 30},
      "NoncurrentVersionExpiration": {"NoncurrentDays": 1},
      "AbortIncompleteMultipartUpload": {"DaysAfterInitiation": 1}
    },
    {
      "ID": "expire-plans-persistent-prod",
      "Status": "Enabled",
      "Filter": {"Prefix": "persistent-prod/plans/"},
      "Expiration": {"Days": 30},
      "NoncurrentVersionExpiration": {"NoncurrentDays": 1},
      "AbortIncompleteMultipartUpload": {"DaysAfterInitiation": 1}
    },
    {
      "ID": "expire-plans-ephemeral-test",
      "Status": "Enabled",
      "Filter": {"Prefix": "ephemeral-test/plans/"},
      "Expiration": {"Days": 30},
      "NoncurrentVersionExpiration": {"NoncurrentDays": 1},
      "AbortIncompleteMultipartUpload": {"DaysAfterInitiation": 1}
    },
    {
      "ID": "expire-plans-ephemeral-prod",
      "Status": "Enabled",
      "Filter": {"Prefix": "ephemeral-prod/plans/"},
      "Expiration": {"Days": 30},
      "NoncurrentVersionExpiration": {"NoncurrentDays": 1},
      "AbortIncompleteMultipartUpload": {"DaysAfterInitiation": 1}
    },
    {
      "ID": "expire-plans-sentry-test",
      "Status": "Enabled",
      "Filter": {"Prefix": "sentry-test/plans/"},
      "Expiration": {"Days": 30},
      "NoncurrentVersionExpiration": {"NoncurrentDays": 1},
      "AbortIncompleteMultipartUpload": {"DaysAfterInitiation": 1}
    },
    {
      "ID": "expire-plans-sentry-prod",
      "Status": "Enabled",
      "Filter": {"Prefix": "sentry-prod/plans/"},
      "Expiration": {"Days": 30},
      "NoncurrentVersionExpiration": {"NoncurrentDays": 1},
      "AbortIncompleteMultipartUpload": {"DaysAfterInitiation": 1}
    },
    {
      "ID": "clean-expired-delete-markers",
      "Status": "Enabled",
      "Filter": {"Prefix": ""},
      "Expiration": {"ExpiredObjectDeleteMarker": true}
    }
  ]
}
```

Apply with the Spaces access key of the state bucket (`tf-state-rw`; the key must be allowed to change bucket configuration). Setting a lifecycle configuration replaces the existing one, so read it first and merge if it is not empty:

```sh
export AWS_ACCESS_KEY_ID=<spaces key id> AWS_SECRET_ACCESS_KEY=<spaces secret>
EP=https://lon1.digitaloceanspaces.com
aws s3api get-bucket-lifecycle-configuration --bucket lax-tf-state --endpoint-url "$EP"   # expect NoSuchLifecycleConfiguration
aws s3api put-bucket-lifecycle-configuration --bucket lax-tf-state --endpoint-url "$EP" \
  --lifecycle-configuration file://plans-lifecycle.json
aws s3api get-bucket-lifecycle-configuration --bucket lax-tf-state --endpoint-url "$EP"   # confirm seven rules
```

If the first `get` returns existing rules, do not put the file as is: add the six `expire-plans-*` rules and the delete-marker rule to that existing `Rules` array, keep every existing rule unchanged, and put the merged result.

If the put fails on a checksum error, retry the same command with `AWS_REQUEST_CHECKSUM_CALCULATION=when_required` set (AWS CLI 2.23 and later against S3-compatible stores). If Spaces rejects the `Filter` form, use the top-level `Prefix` form for each rule instead:

```json
{"ID": "expire-plans-ephemeral-test", "Status": "Enabled", "Prefix": "ephemeral-test/plans/", "Expiration": {"Days": 30}, "NoncurrentVersionExpiration": {"NoncurrentDays": 1}, "AbortIncompleteMultipartUpload": {"DaysAfterInitiation": 1}}
```

The seventh rule, `clean-expired-delete-markers`, is optional. S3 does not allow `ExpiredObjectDeleteMarker` next to `Days` in one rule, so it is a separate rule. It removes only delete markers that no longer have versions behind them, so it can never remove data; because of that it covers the whole bucket rather than six prefixes. Leave it out if Spaces rejects it.

The plan-expiry rules only match `*/plans/` objects. If a workflow later stores plans under another prefix, add a rule for it.
