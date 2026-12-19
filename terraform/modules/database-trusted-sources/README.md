# database-trusted-sources

One `digitalocean_database_firewall` per managed database cluster. The standing rules are one of:

- the environment's App Platform app (`app` type), the default; or
- one `ip_addr` rule per address in `standing_ips`, **instead of** the app rule, when that list is
  non-empty. These are the app's VPC egress private addresses, read after the app joins the VPC
  (the stacks' `app_private_network` and `app_egress_ips`). With an empty list the module behaves
  exactly as before.

`standing_ips` is sensitive and accepts single private IPv4 addresses (`x.x.x.x` or `/32`; 10/8,
172.16/12 or 192.168/16 only), at most 5, no duplicates. The replacement trigger is a hash of the
normalised, sorted list. `standing_rules` is sensitive; `standing_rule_summary` is the same rules with
no address (positions only) for a root output. `bootstrap_trusted_ips` adds the creating job's own address, used at creation only.
`ignore_changes = [rule]` leaves temporary rules added by other jobs alone.

Off by default (`enabled = false`): the module creates nothing until a stack wires it on.
Call it at the stack root after `module.app`.

Destroy trap: removing the firewall from the configuration writes an empty rule set, so the firewall
holds no rules. Never delete the module call; use a `removed` block with `destroy = false`. See `main.tf`.

Replacement window: a change of `app_id` (app rule mode) or of `standing_ips` (address mode) replaces
the firewall as destroy then create, so the rule set is empty from the destroy until the
create: for the whole app recreation, which takes minutes, in app rule mode, and for the apply itself in
address mode. If the create fails the rule set stays empty until the next apply. Temporary rules of running
jobs are dropped, so those jobs fail and are re-run. An app recreation, or a change of the egress
addresses, on prod is an owner-approved event. In address mode the app id does not trigger replacement.

The sweeper (`tools/db-access-sweeper`) takes the same addresses from the secret
`DB_ACCESS_STANDING_IPS` and treats them as the expected standing rules.

Design: `docs/design/database-trusted-sources.md` (section 4.5). Tests: `database-trusted-sources.tftest.hcl`.
