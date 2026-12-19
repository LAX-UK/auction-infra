output "standing_rules" {
  value       = local.standing_rules
  sensitive   = true
  description = "The standing trusted sources: the app rule, or the egress address rules when standing_ips is set."
}

output "standing_rule_summary" {
  value       = local.standing_rule_summary
  description = "The standing rules without any address: the app rule, or one ip_addr entry per address labelled by position."
}

output "bootstrap_rules" {
  value       = local.bootstrap_rules
  sensitive   = true
  description = "The creation-time addresses added next to the standing rule."
}

output "rules" {
  value       = local.rules
  sensitive   = true
  description = "Every rule written at creation: the standing rules first, then the bootstrap addresses."
}
