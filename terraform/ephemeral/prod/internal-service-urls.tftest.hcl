# Plan-only contract for server-to-server addresses in production, with every provider mocked (no
# credentials, nothing read from or written to production). Calls between Bid, the sign-in service
# and LAX Account use App Platform internal addresses, so they keep working while the public hosts
# are behind the maintenance page. Browser-facing and issuer URLs stay public. Run with:
#   cd terraform/ephemeral/prod && terraform init -backend=false && terraform test -filter=internal-service-urls.tftest.hcl

mock_provider "digitalocean" {}
mock_provider "cloudflare" {}
mock_provider "postgresql" {}
mock_provider "random" {}
mock_provider "time" {}
mock_provider "null" {}
mock_provider "local" {}

override_data {
  target = data.terraform_remote_state.persistent
  values = {
    outputs = { digitalocean_project_id = "00000000-0000-4000-8000-000000000000" }
  }
}

override_module {
  target = module.postgres
  outputs = {
    id             = "pg"
    urn            = "do:dbaas:pg"
    host           = "db.invalid"
    port           = 25060
    database_name  = "auction"
    owner_uri      = "postgresql://doadmin:placeholder@db.invalid:25060/auction?sslmode=require"
    ca_certificate = "placeholder"
  }
}

override_module {
  target = module.redis
  outputs = {
    id  = "redis"
    urn = "do:dbaas:redis"
    uri = "rediss://default:placeholder@redis.invalid:25061"
  }
}

override_module {
  target  = module.postgres_rbac
  outputs = {}
}

# Placeholders only: they satisfy the validations and are never sent anywhere (all providers are mocked).
variables {
  digitalocean_token                       = "placeholder"
  cloudflare_api_token                     = "placeholder"
  cloudflare_account_id                    = "placeholder"
  enable_sentry_remote_state               = false
  app_deploy_source                        = "image"
  app_image_tag                            = "0123456789abcdef0123456789abcdef01234567"
  identity_machine_client_secret           = "placeholder-placeholder-placeholder-0000"
  api_ssr_client_ip_token                  = "placeholder-placeholder-0000"
  alert_link_secret                        = "placeholder-placeholder-placeholder-0000"
  oidc_client_secret_lax_bid_web           = "placeholder-placeholder-placeholder-0000"
  oidc_client_secret_lax_account_web       = "placeholder-placeholder-placeholder-0000"
  bid_bff_session_encryption_key           = "0000000000000000000000000000000000000000000000000000000000000000"
  lax_account_session_encryption_key       = "placeholder-placeholder-placeholder-0000"
  staff_email_change_machine_client_secret = "placeholder-placeholder-placeholder-0000"
  data_requests_machine_client_secret      = "placeholder-placeholder-placeholder-0000"
  subject_export_machine_client_secret     = "placeholder-placeholder-placeholder-0000"
  subject_export_reader_client_secret      = "placeholder-placeholder-placeholder-0000"
  terraform_spaces_access_key_id           = "placeholder"
  terraform_spaces_secret_access_key       = "placeholder"
  auth_trusted_proxy_cidrs                 = "192.0.2.0/24"
  api_trusted_proxy_cidrs                  = "192.0.2.0/24"
  web_trusted_proxy_cidrs                  = "192.0.2.0/24"
  account_trusted_proxy_cidrs              = "192.0.2.0/24"
  strict_bid_eligibility_enabled           = "true"
  kyc_onboarding_enabled                   = "true"
  full_buyer_onboarding_enabled            = "true"
  marketing_prompts_enabled                = "true"
}


run "server_to_server_keys_use_internal_addresses" {
  command = plan

  variables {
    account_enabled = true
  }

  assert {
    condition = alltrue([
      for pair in [
        ["web", "INTERNAL_API_URL", "http://api:3001"],
        ["web", "OIDC_INTERNAL_BASE_URL", "http://auth:3003"],
        ["api", "OIDC_INTERNAL_BASE_URL", "http://auth:3003"],
        ["auth", "API_INTERNAL_BASE_URL", "http://api:3001"],
        ["ws", "API_URL", "http://api:3001"],
        ["ws", "OIDC_INTERNAL_BASE_URL", "http://auth:3003"],
        ["ws", "JWKS_URL", "http://auth:3003/.well-known/jwks.json"],
        ["worker", "API_INTERNAL_BASE_URL", "http://api:3001"],
        ["worker", "IDENTITY_INTERNAL_BASE_URL", "http://auth:3003"],
        ["account", "OIDC_INTERNAL_BASE_URL", "http://auth:3003"],
        ["account", "LAX_BID_API_URL", "http://api:3001"],
        ] : anytrue([
          for c in local.components : anytrue([
            for e in c.env : e.key == pair[1] && e.value == pair[2]
          ]) if c.name == pair[0]
      ])
    ])
    error_message = "web, api, auth, ws, worker and account must reach each other at component name and http_port"
  }

  assert {
    condition = alltrue([
      for pair in [
        ["web", "OIDC_ISSUER_URL"],
        ["api", "OIDC_ISSUER_URL"],
        ["auth", "OIDC_ISSUER_URL"],
        ["ws", "OIDC_ISSUER_URL"],
        ["ws", "OIDC_ISSUER"],
        ["account", "OIDC_ISSUER_URL"],
        ["web", "NEXT_PUBLIC_API_URL"],
        ["web", "NEXT_PUBLIC_AUTH_URL"],
        ["web", "NEXT_PUBLIC_WS_URL"],
        ] : anytrue([
          for c in local.components : anytrue([
            for e in c.env : e.key == pair[1] && startswith(e.value, "http") && !startswith(e.value, "http://")
            || e.key == pair[1] && startswith(e.value, "wss://")
          ]) if c.name == pair[0]
      ])
    ])
    error_message = "the issuer and every browser-facing URL must stay public (https or wss)"
  }
}

run "auth_delivery_origin_overrides_with_account" {
  command = plan

  variables {
    account_enabled = true
  }

  assert {
    condition = anytrue([
      for c in local.components : anytrue([
        for e in c.env : e.key == "IDENTITY_DELIVERY_ORIGIN_OVERRIDES" &&
        e.value == "https://lax.bid=http://web:3000,https://api.lax.bid=http://api:3001,https://account.lax.bid=http://account:3040"
      ]) if c.name == "auth"
    ])
    error_message = "auth must deliver to web, api and account at their internal addresses"
  }

  assert {
    condition = alltrue([
      for c in local.components : !anytrue([
        for e in c.env : e.key == "IDENTITY_DELIVERY_ORIGIN_OVERRIDES"
      ]) if c.name != "auth"
    ])
    error_message = "only auth reads IDENTITY_DELIVERY_ORIGIN_OVERRIDES"
  }
}

run "auth_delivery_origin_overrides_without_account" {
  command = plan

  assert {
    condition = anytrue([
      for c in local.components : anytrue([
        for e in c.env : e.key == "IDENTITY_DELIVERY_ORIGIN_OVERRIDES" &&
        e.value == "https://lax.bid=http://web:3000,https://api.lax.bid=http://api:3001"
      ]) if c.name == "auth"
    ])
    error_message = "without account_enabled there is no account delivery mapping"
  }
}

run "white_label_sign_in_settings_stay_on_auth" {
  command = plan

  assert {
    condition = anytrue([
      for c in local.components : length([
        for e in c.env : e.key if startswith(e.key, "ATG_SSO_")
      ]) == 7 if c.name == "auth"
    ])
    error_message = "auth must still carry all seven ATG_SSO_* settings"
  }

  assert {
    condition = alltrue([
      for c in local.components : length([
        for e in c.env : e.key if startswith(e.key, "ATG_SSO_")
      ]) == 0 if c.name != "auth"
    ])
    error_message = "ATG_SSO_* settings belong to auth only"
  }
}

run "cutover_secrets_are_secret_typed_and_web_carries_no_identity_keys" {
  command = plan

  assert {
    condition = alltrue(flatten([
      for c in local.components : [
        for e in c.env : e.type == "SECRET"
        if can(regex("(SECRET|PASSWORD|TOKEN|ENCRYPTION_KEY|_ACCESS_KEY_ID)$", e.key)) && !startswith(e.key, "NEXT_PUBLIC_")
      ]
    ]))
    error_message = "every key ending in a secret-like suffix must be type SECRET"
  }

  assert {
    condition = alltrue([
      for c in local.components : length([
        for e in c.env : e.key if startswith(e.key, "IDENTITY_") || startswith(e.key, "SUBJECT_EXPORT_")
      ]) == 0 if c.name == "web"
    ])
    error_message = "web must not carry sign-in service machine credentials or export keys"
  }
}
