output "id" { value = digitalocean_database_cluster.this.id }
output "urn" { value = digitalocean_database_cluster.this.urn }
output "uri" {
  value     = digitalocean_database_cluster.this.uri
  sensitive = true
}

# Private-network (VPC) connection details. These resolve only from inside the cluster's VPC.
output "private_host" { value = digitalocean_database_cluster.this.private_host }
output "private_network_uuid" { value = digitalocean_database_cluster.this.private_network_uuid }
output "private_uri" {
  value     = digitalocean_database_cluster.this.private_uri
  sensitive = true
}
