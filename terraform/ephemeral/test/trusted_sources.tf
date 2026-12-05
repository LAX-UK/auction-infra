# Database firewalls for the test clusters: the app only (docs/design/database-trusted-sources.md).
# Both calls are OFF (enabled = false), so this stack creates nothing for them yet. Switching one on
# is a separate, deliberate change. Never delete a call to turn it off: see the destroy trap in
# modules/database-trusted-sources/main.tf.

module "postgres_trusted_sources" {
  source                = "../../modules/database-trusted-sources"
  enabled               = false
  cluster_id            = module.postgres.id
  app_id                = module.app.id
  bootstrap_trusted_ips = var.bootstrap_trusted_ips
}

module "redis_trusted_sources" {
  source                = "../../modules/database-trusted-sources"
  enabled               = false
  cluster_id            = module.redis.id
  app_id                = module.app.id
  bootstrap_trusted_ips = var.bootstrap_trusted_ips
}
