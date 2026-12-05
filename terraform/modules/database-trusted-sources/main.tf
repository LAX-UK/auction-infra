# Trusted sources for one managed database cluster: the environment's app, and nothing else standing.
# Design: docs/design/database-trusted-sources.md (D1-D3, D10). Call this module at the stack root
# after module.app so the cluster modules do not depend on the app.
#
# DESTROY TRAP. Deleting digitalocean_database_firewall sends an EMPTY rule set, which reopens the
# cluster to the internet. Terraform destroys the resource whenever it disappears from the
# configuration, so never delete the module call to "turn it off". Use one of:
#   - set enabled = false only on a cluster that is being destroyed in the same run, or
#   - replace the module call with a `removed { from = module.<name>.digitalocean_database_firewall.this
#     lifecycle { destroy = false } }` block, which drops it from state and leaves the rules in place.
# prevent_destroy is deliberately not used: it would block the intended replacement when the app id
# changes and the whole-stack teardown of the ephemeral test environment.
#
# REPLACEMENT WINDOW. A change of app_id replaces the firewall as destroy then create. The destroy
# writes an empty rule set, so the cluster is OPEN for the whole app recreation (minutes, not a
# moment) until the create writes the new rules. If the app create fails, the cluster stays open
# until Terraform is applied again. Temporary rules of running jobs are dropped by the replacement,
# so those jobs fail and are re-run. An app recreation on prod is an owner-approved event.

locals {
  standing_rules = [{ type = "app", value = var.app_id }]

  # Bootstrap addresses are plain /32 hosts; DigitalOcean stores them as given. The variable is
  # sensitive so the runner address stays out of plan text. Terraform refuses a sensitive value as
  # dynamic-block for_each, so iterate over positions instead: only the number of addresses (not the
  # addresses) is made visible with nonsensitive(), and each address keeps its sensitive mark.
  bootstrap_count = nonsensitive(length(var.bootstrap_trusted_ips))
  bootstrap_rules = [for i in range(local.bootstrap_count) : { type = "ip_addr", value = var.bootstrap_trusted_ips[i] }]

  rules = concat(local.standing_rules, local.bootstrap_rules)
}

# Changes whenever the app id changes. It forces the firewall to be replaced so a recreated app is not
# refused by a rule that still names the old app id. Replacement is destroy then create (never
# create_before_destroy: its late destroy would write the empty set after the new rules).
resource "terraform_data" "app_id" {
  count = var.enabled ? 1 : 0
  input = var.app_id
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
    # Terraform must not diff or rewrite it after creation. The sweeper reconciles the standing rule.
    ignore_changes       = [rule]
    replace_triggered_by = [terraform_data.app_id]
  }
}
