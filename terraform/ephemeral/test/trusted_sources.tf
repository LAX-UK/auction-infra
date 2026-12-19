# Database firewalls for the test clusters: the app's VPC egress addresses when app_egress_ips is set,
# otherwise the app rule (docs/design/database-trusted-sources.md).
# Both calls are ON: Terraform owns the test firewalls. Creating one replaces the cluster's whole rule
# set with the standing rules (plus, for Postgres, this run's bootstrap address, which the database
# access step removes after the run). Never delete a call to turn it off: see the destroy trap in
# modules/database-trusted-sources/main.tf.

module "postgres_trusted_sources" {
  source                = "../../modules/database-trusted-sources"
  enabled               = true
  cluster_id            = module.postgres.id
  app_id                = module.app.id
  standing_ips          = var.app_egress_ips
  bootstrap_trusted_ips = var.bootstrap_trusted_ips
}

module "redis_trusted_sources" {
  source       = "../../modules/database-trusted-sources"
  enabled      = true
  cluster_id   = module.redis.id
  app_id       = module.app.id
  standing_ips = var.app_egress_ips
  # No bootstrap address: Terraform never connects to Valkey, and the database access step only
  # opens and closes Postgres, so a runner address here would stay behind.
  bootstrap_trusted_ips = []
}

# The app joins the Postgres cluster's VPC (local.app_vpc_id), and the app's egress addresses are
# trusted by both clusters. That only works when Postgres and Valkey sit in the same VPC.
check "app_private_network_clusters_share_a_vpc" {
  assert {
    condition     = !var.app_private_network || module.postgres.private_network_uuid == module.redis.private_network_uuid
    error_message = "With app_private_network on, Postgres and Valkey must be in the same VPC: the app joins one VPC and its egress addresses are trusted by both clusters."
  }
}
