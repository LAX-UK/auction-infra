# Contract: the art host routes exactly the shop-identity-owned prefixes to art-identity.
# Expected list mirrors SHOP_IDENTITY_OWNED_PREFIXES in the monorepo
# (apps/shop-identity/src/storefront-owned-prefixes.ts). Run with:
#   cd terraform/ephemeral/test && terraform test -filter=art-identity-ingress.tftest.hcl

run "art_identity_ingress_prefixes" {
  command = plan

  module {
    source = "../../modules/storefront-identity-routes"
  }

  variables {
    authority = "test-art.lax.bid"
    component = "art-identity"
  }

  assert {
    condition     = output.path_prefixes == ["/login", "/logout", "/register", "/auth", "/api", "/me", "/commerce"]
    error_message = "art-identity ingress prefixes must equal SHOP_IDENTITY_OWNED_PREFIXES exactly"
  }

  assert {
    condition = alltrue([
      for route in output.path_routes :
      route.authority == "test-art.lax.bid" && route.component == "art-identity"
    ])
    error_message = "every art-identity route must target the art host and the art-identity component"
  }

  assert {
    condition     = [for route in output.path_routes : route.path_prefix] == output.path_prefixes
    error_message = "path_routes must cover each prefix once, in order"
  }
}

run "art_identity_routes_wired_to_art_host" {
  command = plan

  module {
    source = "../../modules/storefront-identity-routes"
  }

  variables {
    authority = "unused"
    component = "unused"
  }

  assert {
    condition = can(regex(
      "module \"art_identity_routes\" \\{\\s*source\\s*=\\s*\"\\.\\./\\.\\./modules/storefront-identity-routes\"\\s*authority\\s*=\\s*local\\.domain\\.art\\s*component\\s*=\\s*\"art-identity\"",
      file("${path.cwd}/main.tf"),
    ))
    error_message = "main.tf must route local.domain.art through module.art_identity_routes to art-identity"
  }

  assert {
    condition     = can(regex("module\\.art_identity_routes\\.path_routes", file("${path.cwd}/main.tf")))
    error_message = "main.tf must pass module.art_identity_routes.path_routes to module.app path_routes"
  }

  assert {
    condition     = can(regex("art\\s*=\\s*\"test-art\\.lax\\.bid\"", file("${path.cwd}/main.tf")))
    error_message = "local.domain.art must be test-art.lax.bid"
  }
}
