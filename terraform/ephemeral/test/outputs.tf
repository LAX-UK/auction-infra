output "environment" {
  value = local.environment
}
output "app_id" {
  value = module.app.id
}
output "default_ingress" {
  value       = module.app.default_ingress
  description = "App Platform default *.ondigitalocean.app hostname; use as the CNAME target in persistent/test."
}
output "postgres_owner_uri" {
  value     = module.postgres.owner_uri
  sensitive = true
}
output "database_ca_certificate" {
  value     = module.postgres.ca_certificate
  sensitive = true
}
output "redis_uri" {
  value     = module.redis.uri
  sensitive = true
}
output "database_url_auth" {
  value     = local.database_url_auth
  sensitive = true
}
output "database_url_api" {
  value     = local.database_url_api
  sensitive = true
}
output "database_url_shop" {
  value     = local.database_url_shop
  sensitive = true
}
output "database_url_worker" {
  value     = local.database_url_worker
  sensitive = true
}
output "identity_machine_client_secret" {
  value     = random_password.identity_machine_secret.result
  sensitive = true
}
output "identity_rate_limit_probe_client_id" {
  value = "identity-acceptance-rate-limit-probe"
}
output "identity_rate_limit_probe_client_secret" {
  value     = random_password.identity_rate_limit_probe_secret.result
  sensitive = true
}
output "auth_metrics_token" {
  value     = random_password.auth_metrics_token.result
  sensitive = true
}
output "oidc_bid_web_client_secret" {
  value     = random_password.oidc_bid_web_secret.result
  sensitive = true
}
output "oidc_shop_web_client_secret" {
  value     = random_password.oidc_shop_web_secret.result
  sensitive = true
}
output "oidc_shop_admin_client_secret" {
  value     = random_password.oidc_shop_admin_secret.result
  sensitive = true
}
output "oidc_account_web_client_secret" {
  value     = random_password.oidc_account_web_secret.result
  sensitive = true
}

output "oidc_art_web_client_secret" {
  value     = random_password.oidc_art_web_secret.result
  sensitive = true
}

output "postgres_cluster_id" {
  value = module.postgres.id
}
output "redis_cluster_id" {
  value = module.redis.id
}
# What each cluster's firewall will hold once database-trusted-sources is wired on: the app rule, or one
# entry per egress address (labelled by position, never the address) when app_egress_ips is set.
# Kept a tuple, built with a for expression and left non-sensitive, so that with defaults it equals
# the value already in state and `terraform plan -detailed-exitcode` stays at 0. Marking it sensitive
# would itself be a plan change (exit 2), so the addresses are simply not in it.
output "standing_trusted_sources" {
  value = {
    postgres = [for r in module.postgres_trusted_sources.standing_rule_summary : r]
    redis    = [for r in module.redis_trusted_sources.standing_rule_summary : r]
  }
}
