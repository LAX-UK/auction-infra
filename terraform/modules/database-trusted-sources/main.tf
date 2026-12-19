# Trusted sources for one managed database cluster: the environment's app, or (when standing_ips is
# set) the app's VPC egress private addresses, and nothing else standing.
# Design: docs/design/database-trusted-sources.md (D1-D3, D10). Call this module at the stack root
# after module.app so the cluster modules do not depend on the app.
#
# DESTROY TRAP. Deleting digitalocean_database_firewall sends an EMPTY rule set: the firewall then
# holds no rules. Terraform destroys the resource whenever it disappears from the
# configuration, so never delete the module call to "turn it off". Use one of:
#   - set enabled = false only on a cluster that is being destroyed in the same run, or
#   - replace the module call with a `removed { from = module.<name>.digitalocean_database_firewall.this
#     lifecycle { destroy = false } }` block, which drops it from state and leaves the rules in place.
# prevent_destroy is deliberately not used: it would block the intended replacement when the app id
# changes and the whole-stack teardown of the ephemeral test environment.
#
# REPLACEMENT WINDOW. A change of app_id (app rule mode) or of standing_ips (address mode) replaces
# the firewall as destroy then create. The destroy writes an empty rule set, so the firewall holds NO
# RULES from the destroy until the create writes the new rules: for the whole app recreation (minutes, not
# a moment) in app rule mode, and for the apply itself in address mode. If the create fails, the
# rule set stays empty until Terraform is applied again. Temporary rules of running jobs are dropped by
# the replacement, so those jobs fail and are re-run. An app recreation, or a change of the egress
# addresses, on prod is an owner-approved event.
#
# STANDING IPS. When standing_ips is non-empty the standing rules are one ip_addr rule per address
# INSTEAD of the app rule. The app id is then not part of the rules and does not trigger replacement.
# Because ignore_changes = [rule] hides later edits of the list from Terraform, a changed list only
# reaches the cluster through the replacement above. The sweeper in enforce mode can also add a
# missing standing address (it never removes one).
#
# The addresses are sensitive end to end so they stay out of plan and apply logs: only their count is
# made visible (nonsensitive(length())), each address keeps its mark, and the replacement trigger is a
# hash of the normalised, sorted list.

locals {
  # Only the number of standing addresses is made visible; each address keeps its sensitive mark.
  standing_count   = nonsensitive(length(var.standing_ips))
  use_standing_ips = local.standing_count > 0

  # Address mode: one ip_addr rule per VPC egress address (iterating positions, as for the bootstrap
  # addresses below). Otherwise the single app rule, as before.
  standing_rules = local.use_standing_ips ? [for i in range(local.standing_count) : { type = "ip_addr", value = var.standing_ips[i] }] : [{ type = "app", value = var.app_id }]

  # The same rules with no address in them: the app id (not a secret) in app rule mode, a position
  # label per address in address mode. Safe for a root output and for plan text.
  standing_rule_summary = local.use_standing_ips ? [for i in range(local.standing_count) : { type = "ip_addr", value = "standing address #${i + 1}" }] : [{ type = "app", value = var.app_id }]

  # Bootstrap addresses are plain /32 hosts; DigitalOcean stores them as given. The variable is
  # sensitive so the runner address stays out of plan text. Terraform refuses a sensitive value as
  # dynamic-block for_each, so iterate over positions instead: only the number of addresses (not the
  # addresses) is made visible with nonsensitive(), and each address keeps its sensitive mark.
  bootstrap_count = nonsensitive(length(var.bootstrap_trusted_ips))
  bootstrap_rules = [for i in range(local.bootstrap_count) : { type = "ip_addr", value = var.bootstrap_trusted_ips[i] }]

  rules = concat(local.standing_rules, local.bootstrap_rules)
}

# Changes whenever the standing rules' source changes: the app id in app rule mode, a hash of the
# normalised (no /32), sorted address list in address mode (a hash keeps the addresses out of state
# diffs; "x" and "x/32" are the same address). It forces the firewall to be replaced so a recreated app is not
# refused by a rule that still names the old app id, and so a new egress address set is written.
# Replacement is destroy then create (never create_before_destroy: its late destroy would write the
# empty set after the new rules). The resource keeps its name so existing state needs no move.
resource "terraform_data" "app_id" {
  count = var.enabled ? 1 : 0
  input = local.use_standing_ips ? sha256(join(",", sort([for ip in var.standing_ips : trimsuffix(ip, "/32")]))) : var.app_id
}

resource "digitalocean_database_firewall" "this" {
  count      = var.enabled ? 1 : 0
  cluster_id = var.cluster_id

  dynamic "rule" {
    for_each = local.rules
    content {
      type  = rule.value.type
      value = rule.value.value
    }
  }

  lifecycle {
    # Other jobs add and remove temporary /32 rules by hand; every write replaces the whole set, so
    # Terraform must not diff or rewrite it after creation. The sweeper reconciles the standing rules.
    ignore_changes       = [rule]
    replace_triggered_by = [terraform_data.app_id]
  }
}
