output "standing_rules" {
  value       = local.standing_rules
  description = "The standing trusted sources: the app only."
}

output "bootstrap_rules" {
  value       = local.bootstrap_rules
  sensitive   = true
  description = "The creation-time addresses added next to the standing rule."
}

output "rules" {
  value       = local.rules
  sensitive   = true
  description = "Every rule written at creation: the standing app rule first, then the bootstrap addresses."
}
