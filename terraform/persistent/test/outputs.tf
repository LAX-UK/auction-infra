output "environment" { value = local.environment }

output "digitalocean_project_id" {
  value       = module.project.id
  description = "Assign ephemeral DB/App resources here (see terraform/ephemeral)."
}

output "maintenance_hosts" {
  value       = module.maintenance.routed_hosts
  description = "Hosts currently behind the maintenance page (empty when maintenance is off)."
}
