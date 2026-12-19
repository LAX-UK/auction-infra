# Database firewalls for the prod clusters: the app's VPC egress addresses when app_egress_ips is set,
# otherwise the app rule (docs/design/database-trusted-sources.md).
# Both calls are OFF (enabled = false), so this stack creates nothing for them yet. Switching one on
# is a separate, deliberate change. Never delete a call to turn it off: see the destroy trap in
# modules/database-trusted-sources/main.tf.

module "postgres_trusted_sources" {
  source                = "../../modules/database-trusted-sources"
  enabled               = false
  cluster_id            = module.postgres.id
  app_id                = module.app.id
  standing_ips          = var.app_egress_ips
  bootstrap_trusted_ips = var.bootstrap_trusted_ips
}

module "redis_trusted_sources" {
  source                = "../../modules/database-trusted-sources"
  enabled               = false
  cluster_id            = module.redis.id
  app_id                = module.app.id
  standing_ips          = var.app_egress_ips
  bootstrap_trusted_ips = var.bootstrap_trusted_ips
}

# The app joins the Postgres cluster's VPC (local.app_vpc_id), and the app's egress addresses are
# trusted by both clusters. That only works when Postgres and Valkey sit in the same VPC.
check "app_private_network_clusters_share_a_vpc" {
  assert {
    condition     = !var.app_private_network || module.postgres.private_network_uuid == module.redis.private_network_uuid
    error_message = "With app_private_network on, Postgres and Valkey must be in the same VPC: the app joins one VPC and its egress addresses are trusted by both clusters."
  }
}
