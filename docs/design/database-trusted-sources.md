# Database trusted sources: app only, temporary access for jobs

Status: design for review. Nothing in this document has been applied. Prod changes wait for the owner's go.
Date: 4 December 2026
Scope: managed Postgres and Valkey clusters for prod and test (DigitalOcean), the App Platform apps that use them, and every GitHub workflow, script and person that connects to them from outside.

Update (19 December 2026): the `app` trusted-source rule did not admit the app when tested on test. The approved route is section 4.5: the app joins the VPC and each firewall trusts the app's VPC egress private addresses as `ip_addr` rules. Sections 2 to 4.4 and 5 to 6 describe the original `app` rule design; where they differ, section 4.5 applies once `standing_ips` is set.

This document lives in the private infra repo on purpose. The monorepo is public, so it must never describe the current network exposure of the databases. Public workflow changes are worded neutrally (see section 8).

## 1. Summary

Today all four managed database clusters accept connections from any internet address. Credentials and TLS are the only protection. Locking prod was planned for the cutover window (private cutover runbook, step W9a) and deferred because GitHub-hosted runner addresses are not fixed.

Owner direction, 4 December: lock each cluster to the app only. Jobs that need the database open a temporary door for their own address and close it when they finish. Use the best-practice approach, do test first, and do nothing on prod until the owner says go.

This design does that in four layers:

1. **Standing rule.** Each cluster trusts exactly one source: the App Platform app of its environment (rule type `app`). Terraform declares the rule and creates the firewall.
2. **Temporary door.** A small GitHub action adds a `/32` rule for the runner's own address, checks that it works, and removes that rule by its UUID in a post step that always runs. Humans use a script in this repo that works the same way.
3. **Safety net.** A scheduled sweeper in this private repo removes temporary rules older than 3 hours. It puts back the standing rule if it is missing, and raises a private issue for anything unexpected and for every prod opening.
4. **Shrinking the need.** A follow-up moves database role management out of Terraform and into the migrate job, which already does most of it. After that, Terraform plans, applies and the weekly drift check no longer need database access.

Valkey gets the same treatment. On prod nothing outside the app uses Valkey, so prod Valkey is the lowest-risk first lock.

## 2. Decisions

Each decision gives the recommended option (**bold**), the reason, and the alternatives considered. Detail is in the sections referenced.

| # | Decision | Recommendation | Why | Alternatives |
|---|---|---|---|---|
| D1 | Standing trusted source on every cluster | **One `app` rule for the environment's App Platform app, and nothing else standing** | The app is the only legitimate permanent client (section 3). `app` rules follow the app across redeploys and scaling without address bookkeeping. | Standing operator or CI addresses (the cutover plan W9a): they rot and widen access permanently. Dedicated egress IPs plus `ip_addr` rules: kept as the fallback if the `app` rule misbehaves (D4). |
| D2 | Where the firewall resource lives in Terraform | **A new module, `modules/database-trusted-sources`, called at stack root after `module.app`. Remove the unused firewall blocks from the cluster modules** | Keeps the cluster modules free of an input that depends on the app. That avoids any dependency cycle with `module.app` (which `depends_on` `module.postgres_rbac`). One module owns one concern. The firewall is not in state today (`count = 0`), so no `moved` block is needed. | Pass `allowed_sources` into the existing modules: works, but couples the cluster modules to the app and hard-codes type `app` (postgres-cluster/main.tf:56-66, redis-cluster/main.tf:52-62). |
| D3 | How Terraform and temporary rules coexist | **Terraform creates the firewall with the standing rules plus the running job's own address (a `bootstrap_trusted_ips` variable that only matters at create time), then uses `lifecycle { ignore_changes = [rule] }` and a replace trigger on the app ID. The sweeper reconciles the standing set** | The provider treats rules as one set and every write replaces all of it (section 5.2). Without `ignore_changes`, two things go wrong: any plan shows other jobs' temporary rules as drift (the Monday drift check would open an issue), and any apply deletes them mid-run. The bootstrap address matters because the run that creates the firewall keeps using the database after the apply (`terraform-test-up.yml:452-453` restores JWKS and seeds); without it, that run would lock itself out. The replace trigger stops a recreated app from being shut out by a rule that names the old app ID. | Full Terraform ownership plus an `extra_trusted_ips` variable for the runner: the apply still removes every other concurrent job's rule, and plans always show drift. Manage the firewall outside Terraform entirely: loses declared state and the creation guarantee on a fresh `terraform-test-up`. |
| D4 | Keep the app on the public hostname or move it to the VPC | **Phase 1 stays on the public hostname behind the `app` rule. Moving to the VPC is a separate later decision, tested on test first (Q5)** | Smallest change that closes the exposure. It needs no connection string changes and no app spec change. Both app specs have `vpc: null` and `egress: null` today. Whether an `app` rule also matches traffic arriving over the private path is not verified. | Move to the VPC now: needs `spec.vpc`, private URIs and new operator outputs all at once, and adds unverified behaviour to the same change. |
| D5 | Mechanism for Terraform runs (plan, apply, drift check, test up and down) | **Now: temporary door for the run. Later: retire the `postgresql` provider from Terraform (D6) so Terraform needs no database access** | The `postgresql` provider refreshes roles and grants during plan and destroy too, not only apply. | Run Terraform inside the platform: not possible with App Platform. Bastion: see section 5.4. |
| D6 | Database roles in Terraform | **Follow-up: move role and default-privilege management into the migrate PRE_DEPLOY job and drop `module.postgres_rbac` with `removed { lifecycle { destroy = false } }`** | The migrate job already creates the roles and sets their passwords (`migrate-roles.ts` `ensureRole` 1598-1619, called from `applyApplicationRoleGrants` 1751-1760). Terraform duplicates that work and is the only reason Terraform touches the database. | Keep it: every Terraform plan, apply and drift run keeps needing a door, including a weekly prod door for the drift check. |
| D7 | Mechanism for maintenance and acceptance jobs | **Temporary door via a shared JavaScript action with a `post` step** | These jobs build monorepo code and run scripts on the runner. App Platform has no on-demand job kind in the pinned provider (only PRE_DEPLOY, POST_DEPLOY and FAILED_DEPLOY). A `post` step runs even when a step fails or the run is cancelled, so cleanup does not depend on every workflow remembering it. | Composite action with an explicit close step `if: always()` in every workflow: works, but cleanup relies on each workflow getting it right. `doctl apps console`: interactive only, not for CI. |
| D8 | Bastion host, larger runners with static IPs, self-hosted runners | **None of them** | Section 5.4. A self-hosted runner on a public repository runs code from fork pull requests. Making that runner trusted by the database would give an attacker a direct route. | — |
| D9 | Serialising firewall writes | **Accept optimistic writes: read, write, wait, re-read to verify, retry with jitter. Never write an empty rule list. The sweeper is the backstop** | The API has only GET and PUT for the whole set, and so does `doctl ... append` and `remove` (section 5.2). GitHub concurrency groups cannot queue more than one pending run; they cancel the older pending one. A lost update needs two writes within about one second. Typical traffic is a few jobs a day. If one happens, it shows as a clear failure and the job is re-run. | Shared per-environment concurrency group across all database workflows: would cancel queued scheduled runs. A lock file in Spaces: extra moving part for a rare race. |
| D10 | Identifying temporary rules | **Any `ip_addr` rule is temporary. Standing rules are `app` only (section 4.5: unless the cluster is configured with `standing_ips`, whose `ip_addr` rules are then the standing rules). A rule is identified and removed by UUID, never by address** | Rules carry no labels (fields are type, value, uuid, created_at). Treating every address rule as temporary makes the sweeper rule simple and safe. | Allow standing address rules: needs an allow-list the sweeper reads, which brings back long-lived holes. |
| D11 | Time limit for temporary rules | **Sweeper removes `ip_addr` rules older than 3 hours, runs every 30 minutes, and alerts on removal. Every job that opens a door sets `timeout-minutes` of 150 or less** | Only three of the database workflows set a job timeout today (`terraform-test-up` 130, `worker-task-test` 30, `sale-paddle-backfill-test` 30); the rest default to GitHub's 6 hours, which would outlive the limit. With a 150-minute cap on every adopting job, a live job's door is never swept. Thirty-minute runs cost about 1,440 Actions minutes a month on the private repo; the Team plan includes 3,000. | 15-minute runs: about 2,880 minutes a month, too close to the plan limit. A DigitalOcean Function on a timer: cheaper, but adds a platform and another place to keep a token. |
| D12 | Where the sweeper runs and how it alerts | **Private infra repo scheduled workflow. Alerts are issues in this repo with label `db-access`, which notify watchers** | Its logs list addresses and rule details, so it must not run in the public repo, where Actions logs are public. The drift check already uses issues as its alert channel. | Email through the DigitalOcean monitor alerts: they cannot carry custom events. Running it inside the app: puts a firewall-writing token in the app, so an app compromise could open the database. |
| D13 | DigitalOcean API token used for doors | **New custom-scoped token `DIGITALOCEAN_DB_ACCESS_TOKEN`, database read and update scopes only, one per GitHub environment, rotated every 90 days** | Least privilege. The maintenance workflows use the general `DIGITALOCEAN_TOKEN` today (its scopes were not verified here, assumed full access). DigitalOcean scopes limit actions per resource type, not per resource, so a test token can still edit the prod firewall. Environment protection (D14) and the sweeper's prod alerts cover that. | Reuse `DIGITALOCEAN_TOKEN`: too much power for a step that only edits trusted sources. OIDC federation: DigitalOcean has no GitHub OIDC token exchange as far as known (to verify). |
| D14 | GitHub `prod` environment protection | **Add a required reviewer (owner plus one named operator) and a deployment branch policy (`main` and `release`) to `prod`. Leave `test` open** | Both environments have no protection rules and no branch policy today (checked 4 Dec). Every prod database job is dispatched by hand, so a reviewer adds little friction and stops a stray run opening a prod door. | No reviewer: any write-access account can dispatch a prod job that opens a door. |
| D15 | Human access | **`scripts/db-access` in this repo (`open`, `close`, `status`, `break-glass`). Every prod opening needs a reason and the owner's prior approval** | Same mechanics as CI, time-boxed by the sweeper, audited by issue. Matches the standing rule that production data is read-only for assistants and operators unless the owner approves. | Console clicks: no audit, and easy to forget to remove. |
| D16 | Break-glass when the app is locked out | **Step 1: re-add the app rule (or the app egress address rules, section 4.5) (`db-access break-glass --restore-app`). Step 2, only if the cause is unclear: remove all rules, which returns the cluster to today's open state (`--open`). The owner and one named operator may run it** | Restores service in one command. Step 2 is never worse than today. | Restore a backup: wrong tool. Recreate the app: changes the app ID and makes the lockout worse. |
| D17 | Rollout order | **Test Valkey, then test Postgres, then a 7-day soak covering one Monday drift check, then (owner go) prod Valkey, then prod Postgres at a quiet hour outside any live sale** | Lowest risk first. Prod Valkey has no outside users. The soak sees every nightly and weekly job at least once. | Postgres first: highest-value lock but the most clients. Lock both engines at once: harder to read failures. |
| D18 | Repository split | **Terraform, sweeper, human script, runbook and this design in the private repo. The public monorepo only gets the neutral action and workflow adoption** | Keeps exposure state and operational specifics out of a public repository. | All in the monorepo: not acceptable. |

## 3. Inventory: who connects to which cluster today

Everything here was checked on 4 December from Terraform on `origin/main` of this repo (`54ba604`), workflows on monorepo `origin/main`, and read-only `doctl` calls. Line numbers refer to those revisions.

### 3.1 Clusters (read-only `doctl databases get` / `firewalls list`)

| Cluster | ID | Engine | Trusted sources | VPC |
|---|---|---|---|---|
| lax-prod-postgres | 1073b09f-a463-4638-9d36-9bb81c88b6a8 | pg 16 | none (open) | 54ddd1c7… (`default-lon1`, the region's default VPC range) |
| lax-test-postgres | 450dec24-6876-497d-84fc-03448317ab8a | pg 16 | none (open) | same |
| lax-prod-redis | 09db56c6-3d82-4468-bfaf-b9a7175a1a29 | valkey | none (open) | same |
| lax-test-redis | 4e9b6eb7-25fc-4e29-9ebb-ad343b161918 | valkey | none (open) | same |

All four clusters have both a public and a private hostname. The cluster modules do not set `private_network_uuid` (postgres-cluster/main.tf:41-49, redis-cluster/main.tf:41-50), so DigitalOcean placed them in the region's default VPC. Neither module exposes `private_host` or `private_uri`.

Terraform already has firewall blocks: postgres-cluster/main.tf:56-66 and redis-cluster/main.tf:52-62. Both have `count = length(var.allowed_sources) > 0 ? 1 : 0` and a hard-coded rule type `app`. Neither stack passes `allowed_sources`, so no firewall resource exists in state.

### 3.2 App Platform components (the only permanent clients)

Both apps are in region `lon` with `vpc: null`, `egress: null` and no `databases` block (read-only `doctl apps get`). Every Postgres URL is built from `module.postgres.host`, which is the public hostname:

- prod: `ephemeral/prod/main.tf:206-208`; owner URI `modules/postgres-cluster/outputs.tf:6-13`
- test: `ephemeral/test/main.tf:315-318`

Every Valkey URL is `module.redis.uri`, which is the public URI (`redis-cluster/outputs.tf:3-6`). **The apps therefore connect over the public endpoint, not the VPC.**

| Env | Component | Postgres (role, via) | Valkey | Source |
|---|---|---|---|---|
| prod | web | — | yes | `cutover_settings.tf:48` |
| prod | api | api_app (`DATABASE_URL`, `DATABASE_URL_API`); auth_app (`DATABASE_URL_AUTH`) | yes | `main.tf:261-266` |
| prod | auth | auth_app | yes | `main.tf:348-354` |
| prod | ws | — | yes | `main.tf:398` |
| prod | worker | worker_app, including the LISTEN connection | yes (BullMQ) | `main.tf:453-457` |
| prod | migrate (PRE_DEPLOY job) | doadmin (`DATABASE_URL_OWNER`) and the role passwords | — | `main.tf:498-512` |
| prod | account | — | yes | `cutover_settings.tf:175` |
| prod | event, clamav | — | — | `main.tf:411`, `main.tf:429` |
| test | web | — | yes | `main.tf:352` |
| test | api | api_app, auth_app | yes | `main.tf:378-383` |
| test | auth | auth_app | yes | `main.tf:473-479` |
| test | shop-identity, art-identity | shop_app | — | `main.tf:534-535`, `567-568` |
| test | shop-api | shop_app | — | `main.tf:602` |
| test | shop-admin, account, ws | — | yes | `main.tf:675`, `712`, `796` |
| test | worker | worker_app, including LISTEN | yes | `main.tf:829-833` |
| test | migrate (PRE_DEPLOY) | doadmin | — | `main.tf:905-906` |
| test | shop, art | — | — | — |

**Worker LISTEN connection.** `apps/worker/src/workers/register-notification-outbox-workers.ts:143` uses `DATABASE_URL_WORKER`. `notification-outbox-wake-listener.ts:25-26` and `:40-47` reconnect with backoff from 1 to 30 seconds, and a health query detects half-open connections. If a firewall change drops established connections, the listener recovers by itself. The pool clients (`DATABASE_POOL_MAX = 8` per component) reconnect on the next checkout.

**The migrate job** runs inside the app as `kind = "PRE_DEPLOY"`, hard-coded in `modules/digitalocean-app/main.tf:190`. An `app` rule should cover it. This is verified on test in step T5.

### 3.3 Terraform (connects from wherever it runs, which is GitHub-hosted runners)

The `postgresql` provider block connects as doadmin to the public host:

- prod: `ephemeral/prod/main.tf:183-192`
- test: `ephemeral/test/main.tf:271-280`

It manages `module.postgres_rbac`: roles, schema usage and default privileges (`modules/postgres-rbac/main.tf:51-94`). Test also has an `import` block for `shop_app` (`ephemeral/test/import.tf`). The provider connects on **plan and refresh as well as apply and destroy**. No Terraform resource connects to Valkey.

### 3.4 GitHub workflows in the public monorepo that reach a real cluster

All of these run on GitHub-hosted runners. They read connection strings from this repo's Terraform state outputs, using the `INFRA_REPO_APP_ID` GitHub App to check out this repo and the Spaces keys to read state. Line numbers point to where each workflow loads the URL or runs Terraform.

| Workflow | Trigger | Env | Connects to | Credential | Lines |
|---|---|---|---|---|---|
| terraform-plan-prod | dispatch | prod | prod pg (provider refresh) | doadmin | 300 |
| terraform-apply-prod | dispatch | prod | prod pg | doadmin | 307 |
| terraform-plan | dispatch, matrix test/prod × layer | both | pg on the ephemeral layer | doadmin | 197 |
| terraform-drift-check | **cron Mon 09:00**, matrix test/prod | both | pg on the ephemeral layer | doadmin | 188 |
| terraform-apply-test | workflow_call (from terraform-test-up) | test | test pg, before the apply: auth-at-rest and directory checks, and the migrate image run on the runner (`scripts/ci/run-test-ephemeral-predeploy-migrate.sh`) | doadmin, auth_app | 289-291, 299-311 |
| terraform-test-up | dispatch | test | test pg (apply and checks) | doadmin | 375, 452-453 |
| terraform-test-down | dispatch (cron disabled, line 11) | test | test pg (destroy) | doadmin | 83 |
| auth-at-rest-maintenance-prod | dispatch | prod | prod pg | auth_app plus doadmin | 83-84 |
| auth-at-rest-maintenance-test | dispatch, call | test | test pg | auth_app plus doadmin | 92-93 |
| jwks-rotate | dispatch, input test or prod | either | pg | doadmin | 67 |
| jwks-restore-active | dispatch, input test or prod | either | pg | doadmin | 72 |
| identity-directory-maintenance-test | dispatch, call | test | test pg | doadmin | 69-70 |
| identity-migration-maintenance-test | dispatch | test | test pg | all roles | 54-56 |
| identity-role-maintenance-test | dispatch | test | test pg | all roles | 53-55 |
| identity-staging-acceptance | **cron 04:00 daily**, dispatch, call | test | test pg | all roles | 160-164 |
| shop-staging-acceptance | **cron 03:00 daily** (seeding path), dispatch, call | test | test pg | shop_app, auth_app, doadmin | 261-273 |
| test-platform-monitoring | **cron 06:00 daily**, dispatch | test | test pg | doadmin, auth_app | 44-46 |
| worker-task-test | dispatch | test | test pg | doadmin, shop_app | 62-63, 115 |
| sale-paddle-backfill-test | dispatch | test | test pg | api_app | 66-67 |
| zoho-crm-maintenance-test | dispatch | test | test pg **and test Valkey** | worker_app, `redis_uri` | 74-76 |

These do **not** reach a real cluster:

- `ci.yml`, `e2e-pr.yml`, `account-e2e-pr.yml`, `art-e2e-pr.yml`, `e2e-stabilization.yml` and `visual-baselines.yml` use service containers on localhost.
- `app-deploy-test.yml` and `app-deploy-prod.yml` only call the App Platform API. Migrations run inside the app.

The three daily test crons (03:00, 04:00, 06:00) will fail the first night after the test lock unless they already use the door. That is why the workflow PRs land before the lock (section 9).

### 3.5 People, third parties and monitoring

- **People.** Occasional connections with doctl-issued credentials. The monorepo runbook `docs/runbooks/thelax-seo-migration.md:120` already tells the operator to add their address and remove it afterwards. The 30 November prod-fork rehearsal used an operator-only firewall on the fork.
- **Third parties.** None connect to the databases directly. Zoho, Stripe, Postmark and ATG call HTTP endpoints of the app.
- **Monitoring.** DigitalOcean monitor alerts and uptime checks (`modules/monitoring/main.tf:44-88`) work from platform metrics and HTTP, not database connections. Sentry has no database access.

## 4. Target state

### 4.1 Standing rules

| Cluster | Standing rule |
|---|---|
| lax-test-postgres, lax-test-redis | `app` → lax-test-app (d8f9fadc-e218-4ab7-a30b-021ce9a36930) |
| lax-prod-postgres, lax-prod-redis | `app` → lax-prod-app (75d5c372-a4a6-4e06-ace7-e26a0743d8f6) |

There are no other standing rules. The public endpoint stays, but only the app and short-lived `/32` doors can reach it.

### 4.2 What DigitalOcean supports (verified from provider v2.85.0 documentation and source)

- `digitalocean_database_firewall` rule types are `droplet`, `k8s`, `ip_addr`, `tag` and `app`. Rules are a set. Create and update send the whole set with PUT, and **delete sends an empty set, which reopens the cluster** (`resource_database_firewall.go`: Create :79, Update :116, Delete :129-133).
- `digitalocean_app` supports `spec.vpc.id` and `spec.egress.type = DEDICATED_IP`.
- `digitalocean_database_cluster` exports `private_host` and `private_uri`, reachable only from resources in the same account and region.

### 4.3 To verify on test (not verifiable from code)

| # | Question | How |
|---|---|---|
| V1 | Does the `app` rule admit every component, including the PRE_DEPLOY migrate job and the worker, when they connect to the **public** hostname? | Steps T3 and T5 |
| V2 | What happens to established connections when the rule set changes? Does a session from an address that is removed stay up? | Step T2 experiment |
| V3 | Does the API accept a PUT with an empty rule list (break-glass `--open`)? | Step T7 drill |
| V4 | Exact custom-token scope names needed for GET and PUT firewall | Step T0 |
| V5 | If the app later joins the VPC, does the `app` rule still match traffic over the private path? | Only if Q5 is approved; separate test |
| V6 | Does `doctl databases firewalls append` keep IPv4 `/32` as given (no normalisation that breaks matching by value)? | Step T2 |
| V7 | Are managed database public endpoints IPv4 only, so a runner's IPv4 address is the one the cluster sees? | Step T2 (connect from a dual-stack machine) |

Fallback if V1 fails: enable `egress { type = "DEDICATED_IP" }` on the app (cost to confirm) and use `ip_addr` rules for the app's egress addresses as standing rules. D10 then needs an allow-list of those addresses in the sweeper.

### 4.4 VPC move (later, Q5)

Attaching the apps to `default-lon1` and switching the app URLs to `private_host` and `private_uri` would keep app traffic off the public path. It needs three things:

- `spec.vpc` in `modules/digitalocean-app`
- new private URL locals for the app
- separate public URL outputs for the operator workflows, which run outside the VPC (today the workflows read the same `database_url_*` outputs the app uses: test `outputs.tf`, prod `outputs.tf:13-25`)

Recommended: do not bundle this with the lock. Decide after the soak.

### 4.5 Egress-address route (approved after the `app` rule failed on test)

Why: the `app` rule did not admit the app when tested (V1). The fallback of section 4.3 is replaced by a route that needs no dedicated egress IP and no public path for the app.

How it works:

1. The app joins the VPC. The stack switch is `app_private_network` (test: already merged; prod: the same switch, default off). The app's own runtime connections then use the private hostnames; the postgresql provider, the rbac module and every stack output keep the public hosts.
2. Once the app is in the VPC, read its egress private address (or addresses) and set the stack variable `app_egress_ips`. Addresses are not written in this repo, in docs or in issues; they live only in the stack's variables and in the sweeper's cluster configuration.
3. Each firewall trusts those addresses. `modules/database-trusted-sources` takes `standing_ips` (the stack passes `var.app_egress_ips`). When it is non-empty the standing rules are one `ip_addr` rule per address **instead of** the `app` rule. When it is empty the module behaves exactly as before.
4. Both calls stay `enabled = false` in both stacks. Switching a firewall on is a separate, deliberate change, after the addresses are known.

Constraints, enforced by the module and the stacks:

- Single private IPv4 addresses (`x.x.x.x` or `/32`; 10/8, 172.16/12 or 192.168/16 only, in the module and in the sweeper), at most 5, no duplicates. `app_egress_ips` and the module's `standing_ips` are sensitive, and the replacement trigger is a hash of the normalised (no `/32`), sorted list, so the addresses stay out of plan and apply logs.
- `app_egress_ips` may be non-empty only while `app_private_network` is true (a validation in both stacks). To roll back, switch the database firewalls off before switching the private network off. The app rule does not admit the app, so clearing `app_egress_ips` is not a way back.
- **Before switching a firewall on**, verify the egress addresses are stable across redeploys and unique to this app (not shared with another app in the VPC). After a test down/up or an app recreation, refresh `app_egress_ips` (and the sweeper secret) from the new app before the firewall is switched on; an address that no longer belongs to the app would shut it out.
- Postgres and Valkey must be in the same VPC as the app. The stacks check that `private_network_uuid` is equal for both clusters when `app_private_network` is on.
- A change of `app_egress_ips` replaces the firewall (destroy, then create), because `ignore_changes = [rule]` hides later edits from Terraform. The firewall holds no rules from the destroy until the create, and temporary rules of running jobs are dropped. Treat a change of the addresses like an app recreation: owner-approved on prod, and never during a job window.
- The app id no longer triggers replacement while `standing_ips` is set (the `app` rule is not in the firewall then).
- Order of rollout for a cluster: join the VPC, read and set the addresses, add the addresses to the sweeper configuration, then switch the firewall on.

Sweeper (`tools/db-access-sweeper`): the addresses come from the secret `DB_ACCESS_STANDING_IPS` (a JSON object keyed by cluster id; optional, absent means none), not from `DB_ACCESS_CLUSTERS`, which is a plain-text variable. When a cluster has them, those `ip_addr` rules are the expected standing rules: never stale, never removed. A missing one is a finding (reported by position, not by value) and enforce mode restores it. An `app` rule is then reported as unexpected but never removed. The sweeper never prints rule values for standing addresses, and they are left out of the prod access log. It also never removes, or counts as stale, an `ip_addr` rule in a private range that is not a configured standing address: it reports it without its value and does not restore an `app` rule over it, so a firewall holding the egress rules survives a missing or stale secret. Without standing addresses the sweeper behaves as before.

`scripts/db-access` is aware of the same rules. A single private IPv4 host `ip_addr` rule (10/8, 172.16/12, 192.168/16, optional `/32`, strict octets) counts as a standing app egress rule, as in the sweeper fail-safe, so `open`, `status` and `break-glass --open` never read the app and the narrow database token is enough. `open` proceeds when the set holds the app rule or such a rule. `status` hides the value of every `ip_addr` rule whose address part is private, whatever its prefix, labels hosts "private address (taken as app egress; the sweeper keeps it)" and ranges "private range (value not shown; the sweeper keeps it)", and never calls them stale. `break-glass --open` removes the app rule and every private-range address rule last. `break-glass --restore-app` reads the app's egress addresses (`doctl apps get`, `.[0].vpc.egress_ips`) with the operator's own doctl context, not the database token, and adds any missing one as an `ip_addr` rule; with no VPC or no egress addresses it adds the app rule as before. If the app cannot be read it always stops without changing anything, because the app rule alone does not admit an app on the VPC; `--restore-app --app-rule` is the deliberate way to add the app rule without the read, for an app known not to be on the VPC. `open` refuses a private address, which the sweeper would keep as an app egress rule. Addresses are never printed or written to the access issue.

## 5. Temporary access for jobs

### 5.1 The action (public monorepo, neutral wording)

A JavaScript action, `.github/actions/temporary-database-access`, with an `inputs` step and a `post` step. It is used once per database job, before the step that loads connection strings.

```yaml
- uses: ./.github/actions/temporary-database-access
  with:
    environment: test            # resolves cluster IDs from Terraform outputs or by name
    clusters: postgres           # postgres | valkey | postgres,valkey
    token: ${{ secrets.DIGITALOCEAN_DB_ACCESS_TOKEN }}
```

**Main step:**

1. **Discover the runner address.** Use IPv4 only (managed database public endpoints are expected to be IPv4 only; to verify, V7). Ask two independent echo services and require them to agree. Mask the address with `::add-mask::`.
2. **For each cluster:**
   1. GET the rule set.
   2. If the set is **empty**, do not write. The cluster is not restricted yet, and adding a lone address rule would shut out the app. This covers a fresh `terraform-test-up`, where Terraform has not created the firewall yet; there the run's address reaches the firewall through `bootstrap_trusted_ips` instead (D3), so the run keeps access after its own apply.
   3. If the set has no `app` rule, fail with a clear error. The app is already locked out and break-glass is needed.
   4. Otherwise append `ip_addr:<addr>` with a read-modify-write.
   5. Wait 3 seconds plus random jitter, re-read and confirm the rule is present. Retry up to 3 times.
   6. Record the address and the rule UUID in the action state (not in the log).
3. **Probe the connection** with a TCP connect to the port, retrying for up to 30 seconds. This catches propagation delay.
4. **Log** exactly one line, identical in every branch: "Database access for this run is ready." Never log the address, the cluster, the rule UUID, or whether a rule was written. Public Actions logs must not reveal whether a cluster is restricted.

**Post step (always runs):**

1. GET the rule set.
2. Remove every `ip_addr` rule whose value is this run's address, by UUID as read in this GET. That covers the rule the main step added, a re-add during a retry, and the bootstrap rule Terraform created. If no such rule exists, or the cluster no longer exists (`terraform-test-down` destroys both), that is success.
3. **Never PUT an empty list.** If removing would leave the set empty, skip the write and fail visibly. The sweeper also raises an issue.
4. Re-read to confirm the removal. Retry up to 3 times.
5. Before removing, re-check the runner address. If it changed mid-job (rare NAT change), remove both.

Terraform workflows use the same action. Because of D3 (`ignore_changes = [rule]`), a plan or apply never shows or removes the run's own rule or another job's rule.

### 5.2 Concurrency and races

The API has only `GET` and `PUT` of the whole set. `doctl databases firewalls append` and `remove` are read-modify-write wrappers (doctl `commands/databases.go`, `RunDatabaseFirewallRulesAppend` and `RunDatabaseFirewallRulesRemove`), so "never replace from a workflow" cannot be literally true. What the design guarantees instead:

- **No workflow ever builds a rule set from its own idea of what should be there.** It always edits the set it just read, by UUID. Terraform no longer writes the set after creation (D3).
- **A lost update needs two writes on the same cluster within about one second.** If an open is lost, the opener's verify-and-retry catches it. If a lost update brings back a removed rule, the sweeper removes it within 3.5 hours.
- **One case is not self-healing:** job A's verified rule removed by job B's stale write after A's verification. A then fails with "connection refused" and the run is re-run. The action's error text says so.
- **Spread the schedules.** The nightly test jobs already run at different times (03:00, 04:00, 06:00, Monday 09:00).
- **No workflow uses a shared concurrency group for database access.** GitHub cancels all but one pending run in a group.

### 5.3 Failure modes

| Failure | Effect | Handling |
|---|---|---|
| Runner killed before the post step | Rule stays | Sweeper removes it after 3 hours and raises an issue |
| DigitalOcean API down at open | Job fails before touching data | Re-run |
| DigitalOcean API down at close | Rule stays | Post step fails visibly; sweeper removes it |
| Echo services disagree or are unreachable | Job fails before opening | Re-run. Two providers reduce the chance |
| Runner address changes mid-job | Database steps fail | Re-run. The post step removes both addresses |
| App rule missing when a job starts | Job fails at open | Break-glass (D16); the issue explains why |
| Someone adds a standing `ip_addr` rule by hand | Sweeper treats it as temporary | Removed at 3 hours, with an alert naming it |
| App recreated while the cluster stays | Rule names the old app ID; the new app is refused | Terraform's replace trigger rewrites the rule in the same apply; the sweeper restores the app rule from the `app_id` output within 30 minutes as a backstop |
| Two runs share one public address | One run's close removes the other's rule | Unlikely on GitHub-hosted runners; the other run fails with "connection refused" and is re-run |
| Firewall replaced because the app id changed | Replacement is destroy then create, so the rule set is empty (cluster open) for the whole app recreation, which takes minutes. If the app create fails it stays open until re-applied. Temporary rules of running jobs are dropped | Jobs fail and are re-run. An app recreation on prod is an owner-approved event; re-apply at once if the app create fails |

### 5.4 Options considered and rejected

- **(b) Run jobs inside the platform.** App Platform jobs in provider 2.85.0 are PRE_DEPLOY, POST_DEPLOY or FAILED_DEPLOY only, with no on-demand or input-driven run. `doctl apps console` is an interactive session. These jobs are monorepo scripts run by hand with inputs, often in dry-run mode, so moving them would mean a deploy per run. This stays right for migrations, which already run this way. If DigitalOcean adds manually triggered jobs, revisit for prod maintenance.
- **(c) Bastion or tunnel in the VPC.** Adds a standing server to patch and harden. The runner would still need a door to the bastion's SSH port, which is the same problem one hop away. A standing `droplet` trusted source also widens the standing set.
- **(d) GitHub larger runners with static IPs.** Billed per minute even for public repositories, which lose the free standard runners for those jobs. The static range belongs to the organisation's runner pool, so any workflow on that pool, including ones triggered by pull requests, could reach the database. The door would become permanent.
- **(e) Self-hosted runners.** The monorepo is public. GitHub warns not to use self-hosted runners with public repositories, because a fork pull request can run arbitrary code on the runner. A self-hosted runner trusted by the database would hand that code a direct network path to production data. Not acceptable.

### 5.5 Recommendation per job type

| Job type | Now | After D6 |
|---|---|---|
| Terraform plan, apply, drift, test up and down | Door on Postgres (ephemeral layer only; persistent and Sentry layers need none) | No door. Terraform only talks to the DigitalOcean API |
| Maintenance, backfill and acceptance workflows | Door on the clusters they use (`zoho-crm-maintenance-test` opens Postgres and Valkey) | Same |
| Migrations | None. They run inside the app | Same |
| Humans | `scripts/db-access` (section 7) | Same |

## 6. Safety net: sweeper and audit

A workflow in this repo, `.github/workflows/database-access-sweeper.yml`, runs every 30 minutes and can also be dispatched by hand.

**Inputs:** the four cluster IDs and two app IDs, from Terraform outputs of both ephemeral states (`postgres_cluster_id`, `redis_cluster_id`, `app_id`). They are not hard-coded.

**Rules:**

1. **Standing rule missing** (no `app` rule for the environment's app, or, when the cluster is configured with `standing_ips`, one of those addresses) while the set is not empty: re-add it and raise a P1 issue. With `standing_ips` an `app` rule is unexpected (alert only).
2. **Set is empty** on a cluster that should be locked (flag per environment, switched on at T3 or T5 and P2 or P3): alert. Re-apply the standing rule only if `auto_relock` is on (Q4).
3. **`ip_addr` rule older than 3 hours:** remove it by UUID and raise an issue with the address, created_at and UUID.
4. **Any other rule type** (`droplet`, `k8s`, `tag`, or an `app` rule for another app): alert only, never auto-remove.
5. **Any prod `ip_addr` rule, whatever its age:** comment on a rolling "prod database access" issue, so every prod opening is visible.

**Modes:** `report` (first week on each environment) and then `enforce`.

**Audit trail:**

- The sweeper's private issues have the UUID, address and created_at of every rule it sees.
- The sweeper links each address rule to the monorepo workflow runs that were in progress when the rule was created (the public repo's run list is readable through the API), and records the run URLs in the issue.
- `scripts/db-access` writes the operator's name and reason into the same issue.

The public run logs carry nothing about rules, by design (section 5.1). DigitalOcean's own audit of firewall changes was not checked (to verify; not relied on).

**Token:** the sweeper uses the same narrow `DIGITALOCEAN_DB_ACCESS_TOKEN` scope, as a secret of this private repo.

## 7. Human access

`scripts/db-access` in this repo is a bash script. It needs `doctl`, `jq` and `curl`.

```
db-access open   <test|prod> <postgres|valkey> --reason "<text>"   # adds own /32, prints rule UUID, records in ~/.cache/lax-db-access
db-access close  <test|prod> <postgres|valkey>                     # removes the recorded UUID (never writes an empty set)
db-access status <test|prod>                                       # lists rules with age; flags stale ones
db-access break-glass <test|prod> --restore-app                    # re-adds the app rule for that environment
db-access break-glass <test|prod> --open                           # removes every rule (returns to the unlocked state); asks to type the env name
```

- **Time box.** `open` prints the 3-hour sweeper limit and suggests `close`. It also sets a shell `trap` so that closing the terminal that ran `open --wait` removes the rule.
- **Prod.** `open prod` refuses to run without `--reason` and prints the standing rule: production data is read-only for assistants and operators unless the owner has approved the task. The sweeper comments every prod opening on the rolling issue (section 6, rule 5), so the owner sees each one.
- **Who may break glass.** The owner and one named operator (Q2). Assistants never run `break-glass` on prod without the owner's explicit instruction in that session.
- **Break-glass checks.** After `--restore-app`, check each `/health/ready` endpoint and run the rules list. After `--open`, raise a P0 issue and re-lock with `--restore-app` once the cause is understood. Both commands are drilled on test in step T7.

## 8. What goes in which repository

| Item | Repo | Wording rule |
|---|---|---|
| This design, the runbook (break-glass, IDs, verification results) | private | full detail allowed |
| `modules/database-trusted-sources`, stack wiring, outputs, `*.tftest.hcl` | private | — |
| Sweeper workflow, `scripts/db-access` and its tests | private | — |
| `.github/actions/temporary-database-access` and its unit tests | public | "Allow this run's address for the duration of the job." Never say the clusters are or were open, never name cluster IDs, never log addresses |
| Adoption in the workflows in section 3.4 | public | Same wording. The PR body says it adds a short-lived access step before database steps |
| `DIGITALOCEAN_DB_ACCESS_TOKEN` secrets, `prod` environment protection | GitHub settings | — |

**Release branch.** Prod workflows dispatched from `release` must carry the same action, so port it to `release` as well (rule: every release change also lands on main, and the reverse for workflow prerequisites). Log the pair.

## 9. PR breakdown

Order matters: the doors must be in the workflows before any lock is applied. All PRs are small. Those marked **IR** need an independent review before merge.

| # | Repo | PR | Depends on | IR |
|---|---|---|---|---|
| I-1 | private | `modules/database-trusted-sources` (validated rule objects, `bootstrap_trusted_ips` for create time, `ignore_changes = [rule]`, replace trigger on the app ID, refuses an empty rule list). Remove the unused firewall blocks and `allowed_sources` from the cluster modules. Add `postgres_cluster_id`, `redis_cluster_id` and `standing_trusted_sources` outputs to both ephemeral stacks. Module not yet called. tftest with `mock_provider` covers: renders the `app` rule; rejects an empty list; rejects `0.0.0.0/0` and non-/32 `ip_addr`; rejects unknown types | — | yes |
| M-1 | public | `temporary-database-access` action: pure logic in plain functions with `node --test` tests (empty set → no-op, missing app rule → fail, never PUT empty, remove by UUID only, address mismatch). Actionlint passes | — | yes |
| M-2 | public | Adopt M-1 in the test workflows and `terraform-test-up`, `-down` and `-apply-test` (no-op while the test firewall is empty). Set `timeout-minutes` of 150 or less on every adopting job. Pass the runner address as `TF_VAR_bootstrap_trusted_ips` in Terraform runs | M-1, I-1 outputs | — |
| M-3 | public | Adopt M-1 in the prod-capable workflows: `terraform-plan-prod`, `-apply-prod`, `terraform-plan`, `terraform-drift-check`, `auth-at-rest-maintenance-prod`, `jwks-rotate`, `jwks-restore-active`. Same timeout and bootstrap rules as M-2. Port to `release` | M-1 | yes |
| I-2 | private | Sweeper workflow (report mode) and `scripts/db-access` with bats or shell tests on recorded JSON | I-1 | yes |
| I-3 | private | Wire `database-trusted-sources` for **test Valkey** (`app` rule) | M-2, I-2 | — |
| I-4 | private | Wire it for **test Postgres** | I-3 verified | — |
| I-5 | private | Runbook with verification results (V1–V6) and break-glass drill notes | T7 | — |
| I-6 | private | Wire **prod Valkey**, then **prod Postgres** (two PRs, each applied only on the owner's go) | soak, owner go | yes |
| I-7 | private + public | D6: move default privileges into `migrate-roles.ts` (public), `removed` block for `module.postgres_rbac` and drop the `postgresql` provider (private), then remove the door from Terraform workflows (public) | after prod lock | yes |

**Tests:**

- `terraform test` for the new module and stack outputs, extending the existing `*.tftest.hcl` pattern (for example `modules/digitalocean-app/component-image-tags.tftest.hcl`). Add the module to `.github/workflows/terraform-test.yml`.
- `terraform validate` on both ephemeral stacks to prove there is no dependency cycle.
- Unit tests for the action logic, actionlint in CI, and shell tests for `db-access`.

## 10. Rollout

Rule for every step: one change, then verify, then continue. Each step has its rollback ready before it starts. "Remove the standing rule" returns a cluster to today's state: an empty set, open.

### 10.1 Test

| Step | Action | Verify | Rollback |
|---|---|---|---|
| T0 | Create `DIGITALOCEAN_DB_ACCESS_TOKEN` (test environment, and this repo) with database read and update scopes only | The token lists the test firewall rules; a call outside its scopes (for example listing Droplets) is denied. The write scope is proven in T2 (V4) | Revoke the token |
| T1 | Merge I-1, M-1, M-2 and I-2 (report mode). Run `sale-paddle-backfill-test` dry run and `zoho-crm-maintenance-test` dry run | Jobs pass; the action wrote nothing (rule list unchanged, checked with `doctl`); the public log shows only the neutral line. Sweeper reports four open clusters to a private issue | Revert PRs (no live change) |
| T2 | Experiment on **test Valkey** by hand, before any Terraform change. A lone address rule would shut the app out, so add the app rule first: `doctl databases firewalls append 4e9b6eb7-25fc-4e29-9ebb-ad343b161918 --rule app:d8f9fadc-e218-4ab7-a30b-021ce9a36930`. Then `db-access open test valkey`, connect with `valkey-cli`, run `db-access close` while still connected, and try a new connection | Behaviour of the established session recorded (V2); the new connection is refused; the rule value matches as given (V6); app health and BullMQ processing stay normal while locked | `doctl databases firewalls remove 4e9b6eb7-25fc-4e29-9ebb-ad343b161918 --uuid <app-rule>` (back to open) |
| T3 | Remove the hand-made rule from T2, then apply I-3 through the normal ephemeral test path (`terraform-test-up`) so Terraform creates the firewall with the `app` rule | web, api, auth, ws, shop-admin, account `/health/ready`; sign-in on test; a bid shows live via ws; worker processes BullMQ jobs (queue depth falls); `zoho-crm-maintenance-test` dry run opens and closes its Valkey door | `doctl databases firewalls remove 4e9b6eb7… --uuid <app-rule>` (open again), then revert I-3 |
| T4 | Run every test workflow in section 3.4 that touches Postgres once more (doors still no-op) | All green | — |
| T5 | Apply I-4: test Postgres locked to the app. Then push a trivial deploy to test | The applying run's post-apply steps (JWKS restore, seed check) still connect through the bootstrap rule, and its post step removes that rule; PRE_DEPLOY migrate succeeds (V1 for the job); api, auth, shop-api, shop-identity, art-identity healthy; worker log shows the outbox LISTEN connection up; sign-in, place a bid, Shop checkout on test; `terraform-plan` (test, ephemeral) via door with **no diff** on the firewall; `identity-role-maintenance-test` and `worker-task-test` dry runs; `sale-paddle-backfill-test` dry run; `auth-at-rest-maintenance-test` verify mode; `jwks-rotate` with `dry_run` on test | `doctl databases firewalls remove 450dec24… --uuid <app-rule>`, then revert I-4 |
| T6 | Sweeper to `enforce` on test. Add `ip_addr:192.0.2.10/32` (TEST-NET, unroutable) by hand | Removed after 3 hours; issue raised; the app rule is left alone | Switch back to `report` |
| T7 | Break-glass drill on test: `db-access break-glass test --open`, then `--restore-app` | V3 answered; health stays green; commands recorded in I-5 | `--restore-app` |
| T8 | Soak 7 days, including one Monday | Nightly 03:00, 04:00 and 06:00 jobs and the Monday drift check pass; no stale-rule alerts other than T6; no app connection errors in Sentry | Remove the app rule on the affected cluster |

### 10.2 Prod (only after the owner's go)

| Step | Action | Verify | Rollback |
|---|---|---|---|
| P0 | Owner go. Confirm no live sale and pick a quiet hour. Add `prod` environment reviewer and branch policy (D14). Create the prod token. Merge M-3 to main and `release` | `terraform-plan-prod` runs with a door (no-op while open) and needs approval | Remove the protection rule |
| P1 | Sweeper `report` on prod | Issue lists the prod clusters as open | — |
| P2 | Apply I-6a: prod Valkey `app` rule | api, auth, ws, web, account `/health/ready`; sign-in; live bid update through ws; worker queue drains | `doctl databases firewalls remove 09db56c6-3d82-4468-bfaf-b9a7175a1a29 --uuid <app-rule>` |
| P3 | After 24 hours clean, apply I-6b: prod Postgres `app` rule | Same health checks plus a trivial prod deploy only if one is already planned (the PRE_DEPLOY migrate job); worker LISTEN up; `terraform-plan-prod` no diff via door; drift check next Monday passes | `doctl databases firewalls remove 1073b09f-a463-4638-9d36-9bb81c88b6a8 --uuid <app-rule>` |
| P4 | Sweeper `enforce` on prod after 7 clean days | — | `report` |

**Blast radius if a rule is wrong.** New connections from the app are refused. API, auth and worker health go red. App Platform restarts unhealthy instances, which cannot reconnect either. Whether established pooled connections survive is answered in T2 (V2); until then, assume the worst case: a full outage of database-backed routes within seconds. Rollback is one command and takes effect in seconds.

## 11. Open questions for the owner

| # | Question | Recommended default |
|---|---|---|
| Q1 | Soak time on test before asking for the prod go | 7 days including one Monday |
| Q2 | Who may run break-glass on prod | Owner and one named operator; assistants only on the owner's explicit instruction |
| Q3 | Required reviewer on the GitHub `prod` environment (affects every prod job, not only doors) | Yes: owner plus one operator; branch policy `main` and `release` |
| Q4 | Should the sweeper re-lock a cluster it finds fully open (auto-relock), or only alert? | Alert only for the first month, then auto-relock on prod |
| Q5 | Move the apps to the VPC private hostnames later (section 4.4) | Not now; review after the prod lock and D6 |
| Q6 | Approve D6 (Terraform stops managing database roles; the migrate job owns them) | Yes, as the step after the prod lock |
| Q7 | Prod lock timing relative to sales | A weekday morning with no live or closing sale, owner online |
| Q8 | Sweeper time limit for temporary rules | 3 hours, with every door-opening job capped at 150 minutes |

## 12. Relation to earlier plans

This supersedes the cutover runbook step W9a (append `app` and a standing operator address with doctl outside Terraform). Two things change: there is no standing operator address, and Terraform declares the standing rule. The W9a rollback note (remove the rule by UUID) still applies and is the rollback in section 10.
