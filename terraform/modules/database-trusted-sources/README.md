# database-trusted-sources

One `digitalocean_database_firewall` per managed database cluster. The standing rule is the
environment's App Platform app (`app` type). `bootstrap_trusted_ips` adds the creating job's own
address, used at creation only. `ignore_changes = [rule]` leaves temporary rules added by other jobs
alone, and a change of `app_id` replaces the firewall.

Off by default (`enabled = false`): the module creates nothing until a stack wires it on.
Call it at the stack root after `module.app`.

Destroy trap: removing the firewall from the configuration writes an empty rule set and reopens the
cluster. Never delete the module call; use a `removed` block with `destroy = false`. See `main.tf`.

Replacement window: a change of `app_id` replaces the firewall as destroy then create, so the rule set
is empty (cluster open) for the whole app recreation, which takes minutes. If the app create fails the
cluster stays open until the next apply. Temporary rules of running jobs are dropped, so those jobs
fail and are re-run. An app recreation on prod is an owner-approved event.

Design: `docs/design/database-trusted-sources.md`. Tests: `database-trusted-sources.tftest.hcl`.
