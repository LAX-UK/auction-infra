# Static contract: server-to-server calls use App Platform internal addresses, so they keep working
# while the public Bid hosts are behind the maintenance page. Browser-facing and issuer URLs stay public.
# Run with: cd terraform/ephemeral/test && terraform test -filter=internal-service-urls.tftest.hcl

run "internal_addresses_use_component_name_and_port" {
  module {
    source = "../../modules/stack-source"
  }

  variables {
    stack_dir = "."
  }

  assert {
    condition     = can(regex("api_internal_url\\s*=\\s*\"http://api:3001\"", output.main_tf))
    error_message = "api_internal_url must be http://api:3001 (api http_port)"
  }

  assert {
    condition     = can(regex("auth_internal_url\\s*=\\s*\"http://auth:3003\"", output.main_tf))
    error_message = "auth_internal_url must be http://auth:3003 (auth http_port)"
  }
}

run "server_to_server_keys_use_internal_addresses" {
  module {
    source = "../../modules/stack-source"
  }

  variables {
    stack_dir = "."
  }

  assert {
    condition = alltrue([
      for key in [
        "INTERNAL_API_URL",
        "LAX_BID_API_URL",
        "API_URL",
        "BID_API_INTERNAL_BASE_URL",
      ] : can(regex("\"${key}\", value = local\\.api_internal_url", output.main_tf))
    ])
    error_message = "web, account, ws and shop-admin must reach the Bid API at local.api_internal_url"
  }

  assert {
    condition     = length(regexall("\"API_INTERNAL_BASE_URL\", value = local\\.api_internal_url", output.main_tf)) == 2
    error_message = "auth and worker must reach the Bid API at local.api_internal_url"
  }

  assert {
    condition     = length(regexall("\"OIDC_INTERNAL_BASE_URL\", value = local\\.auth_internal_url", output.main_tf)) == 8
    error_message = "web, api, ws, account, shop-api, shop-admin, shop-identity and art-identity must use auth's internal address for OIDC discovery"
  }

  assert {
    condition     = can(regex("\"JWKS_URL\", value = \"\\$\\{local\\.auth_internal_url\\}/\\.well-known/jwks\\.json\"", output.main_tf))
    error_message = "ws must fetch JWKS from auth's internal address"
  }

  assert {
    condition     = can(regex("bid_api_internal_url\\s*=\\s*local\\.api_internal_url", output.feature_settings_tf)) && can(regex("identity_internal_url\\s*=\\s*local\\.auth_internal_url", output.feature_settings_tf))
    error_message = "shop-api and worker must use the internal Bid API and auth addresses"
  }
}

run "no_server_to_server_key_uses_a_public_address" {
  module {
    source = "../../modules/stack-source"
  }

  variables {
    stack_dir = "."
  }

  assert {
    condition = !anytrue([
      for key in ["INTERNAL_API_URL", "LAX_BID_API_URL", "API_URL", "BID_API_INTERNAL_BASE_URL", "API_INTERNAL_BASE_URL", "OIDC_INTERNAL_BASE_URL"] :
      can(regex("\"${key}\", value = local\\.(api_public_url|oidc_issuer_url)", output.main_tf))
    ])
    error_message = "internal-address keys must not point at the public hosts"
  }
}

run "issuer_stays_public" {
  module {
    source = "../../modules/stack-source"
  }

  variables {
    stack_dir = "."
  }

  assert {
    condition     = length(regexall("\"OIDC_ISSUER_URL\", value = local\\.oidc_issuer_url", output.main_tf)) == 8
    error_message = "OIDC_ISSUER_URL must stay the public issuer on every component that sets it"
  }
}

run "auth_delivery_origin_overrides_map_public_origins_to_component_addresses" {
  module {
    source = "../../modules/stack-source"
  }

  variables {
    stack_dir = "."
  }

  assert {
    condition     = length(regexall("\"IDENTITY_DELIVERY_ORIGIN_OVERRIDES\", value = local\\.delivery_origin_overrides", output.main_tf)) == 1
    error_message = "auth must set IDENTITY_DELIVERY_ORIGIN_OVERRIDES from local.delivery_origin_overrides"
  }

  assert {
    condition = alltrue([
      for pair in [
        "\\$\\{local\\.web_origin\\}=http://web:3000",
        "\\$\\{local\\.api_public_url\\}=\\$\\{local\\.api_internal_url\\}",
        "https://\\$\\{local\\.domain\\.account\\}=http://account:3040",
        "https://\\$\\{local\\.domain\\.shop\\}=http://shop:3020",
        "https://\\$\\{local\\.domain\\.shop_admin\\}=http://shop-admin:3030",
        "https://\\$\\{local\\.domain\\.art\\}=http://art:3050",
      ] : can(regex("\"${pair}\"", output.main_tf))
    ])
    error_message = "every component receiving back-channel logout or security events must map its public origin to its internal address and http_port"
  }
}
