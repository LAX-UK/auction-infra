output "routed_hosts" {
  value       = sort(keys(cloudflare_workers_route.maintenance))
  description = "Hosts currently behind the maintenance page."
}
