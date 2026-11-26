# Plan-only contract for the LAX Account component, with every provider mocked (no credentials,
# nothing read from or written to production). Run with:
#   cd terraform/ephemeral/prod && terraform init -backend=false && terraform test -filter=account-component.tftest.hcl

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

run "account_enabled_renders_component" {
  command = plan

  variables {
    account_enabled = true
  }

  assert {
    condition     = length([for s in module.app.spec_services : s if s.name == "account"]) == 1
    error_message = "account_enabled = true must add exactly one account service"
  }

  assert {
    condition = alltrue([
      for s in module.app.spec_services : (
        s.image_repository == "lax-prod-account" &&
        s.image_tag == var.app_image_tag &&
        s.http_port == 3040 &&
        s.instance_size == "professional-xs" &&
        s.instance_count == 1 &&
        s.health_check_path == "/health/ready"
      ) if s.name == "account"
    ])
    error_message = "account must pull lax-prod-account at the deploy SHA on port 3040, run 1 x professional-xs and be admitted on /health/ready"
  }

  assert {
    condition     = contains(module.app.spec_domains, "account.lax.bid")
    error_message = "account.lax.bid must be attached to the app"
  }

  assert {
    condition = length([
      for r in module.app.spec_ingress_rules : r
      if r.authority == "account.lax.bid" && r.path_prefix == "/" && r.component == "account"
    ]) == 1
    error_message = "account.lax.bid / must route to the account component"
  }
}

run "account_disabled_by_default" {
  command = plan

  assert {
    condition     = length([for s in module.app.spec_services : s if s.name == "account"]) == 0
    error_message = "without account_enabled the app must not contain an account service"
  }

  assert {
    condition     = !contains(module.app.spec_domains, "account.lax.bid")
    error_message = "without account_enabled account.lax.bid must not be attached"
  }
}

run "subject_export_bucket_is_private_and_expires" {
  command = plan

  assert {
    condition     = digitalocean_spaces_bucket.subject_exports.acl == "private"
    error_message = "the Download my data bucket must be private"
  }

  assert {
    condition = anytrue([
      for rule in digitalocean_spaces_bucket.subject_exports.lifecycle_rule :
      rule.enabled && rule.prefix == "subject-exports/" && one(rule.expiration).days == 8
    ])
    error_message = "objects under subject-exports/ must expire after 8 days"
  }

  assert {
    condition     = alltrue([for g in digitalocean_spaces_key.subject_export_read.grant : g.permission == "read"])
    error_message = "the sign-in service's export key must be read-only"
  }

  assert {
    condition = alltrue([
      for g in digitalocean_spaces_key.subject_export_write.grant :
      g.permission == "readwrite" && g.bucket == digitalocean_spaces_bucket.subject_exports.name
    ])
    error_message = "the worker's export key must be readwrite on the export bucket only"
  }
}
