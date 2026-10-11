terraform {
  required_version = "= 1.9.8"
}

# Paths a storefront host routes to its shop-identity BFF deployment.
# Must equal SHOP_IDENTITY_OWNED_PREFIXES in the monorepo
# (apps/shop-identity/src/storefront-owned-prefixes.ts).
locals {
  path_prefixes = ["/login", "/logout", "/register", "/auth", "/api", "/me", "/commerce"]
}

variable "authority" {
  type        = string
  description = "Storefront hostname (e.g. test-art.lax.bid)."
}

variable "component" {
  type        = string
  description = "App Platform component running shop-identity for this hostname."
}

output "path_prefixes" {
  value = local.path_prefixes
}

output "path_routes" {
  value = [
    for prefix in local.path_prefixes : {
      authority   = var.authority
      path_prefix = prefix
      component   = var.component
    }
  ]
}
