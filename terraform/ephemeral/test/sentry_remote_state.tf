variable "enable_sentry_remote_state" {
  type        = bool
  default     = true
  description = "Read DSN outputs from sentry/test remote state. Set false when the sentry layer has not been applied yet."
}

data "terraform_remote_state" "sentry" {
  count = var.enable_sentry_remote_state ? 1 : 0

  backend = "s3"
  config = {
    bucket = "lax-tf-state"
    region = "lon1"
    key    = "sentry-test/terraform.tfstate"
    endpoints = {
      s3 = "https://lon1.digitaloceanspaces.com"
    }

    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true

    use_path_style = false
  }
}

locals {
  sentry_dsns        = var.enable_sentry_remote_state ? try(nonsensitive(data.terraform_remote_state.sentry[0].outputs.dsns), {}) : {}
  sentry_app_config  = var.enable_sentry_remote_state ? try(data.terraform_remote_state.sentry[0].outputs.app_config, {}) : {}
  sentry_cron_slugs  = var.enable_sentry_remote_state ? try(jsonencode(data.terraform_remote_state.sentry[0].outputs.cron_slugs), "{}") : "{}"
  sentry_runtime_env = local.environment == "prod" ? "production" : "test"
  sentry_dsn_env_keys = {
    web           = "SENTRY_DSN_WEB"
    api           = "SENTRY_DSN_API"
    auth          = "SENTRY_DSN_AUTH"
    ws            = "SENTRY_DSN_WS"
    worker        = "SENTRY_DSN_WORKER"
    art           = "SENTRY_DSN_ART"
    shop          = "SENTRY_DSN_SHOP"
    shop-api      = "SENTRY_DSN_SHOP_API"
    shop-identity = "SENTRY_DSN_SHOP_IDENTITY"
    account       = "SENTRY_DSN_ACCOUNT"
    shop-admin    = "SENTRY_DSN_ADMIN"
  }

  # Account and LAX Admin have no project in sentry/test yet: their DSN comes from the variables
  # (fed from the GitHub secrets of the same name). A project in remote state wins once it exists.
  sentry_fallback_dsns = {
    account    = nonsensitive(var.sentry_dsn_account)
    shop-admin = nonsensitive(var.sentry_dsn_admin)
  }
  sentry_fallback_app_config = {
    account    = { traces_sample_rate = 0.05, profiles_sample_rate = 0 }
    shop-admin = { traces_sample_rate = 0.05, profiles_sample_rate = 0 }
  }

  sentry_next_public_dsn_keys = {
    web  = "NEXT_PUBLIC_SENTRY_DSN_WEB"
    art  = "NEXT_PUBLIC_SENTRY_DSN_ART"
    shop = "NEXT_PUBLIC_SENTRY_DSN_SHOP"
  }

  # SENTRY_RELEASE is image-owned (baked at DOCR build from IMAGE_SHA). Never inject it here:
  # App Platform spec env overrides the container ENV and breaks deploy readiness contracts.
  sentry_common_env = [
    { key = "SENTRY_ENVIRONMENT", value = local.sentry_runtime_env, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
    { key = "SENTRY_ORG", value = var.sentry_organization_slug, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
  ]

  sentry_build_env = var.sentry_auth_token != "" ? [
    { key = "SENTRY_AUTH_TOKEN", value = var.sentry_auth_token, type = "SECRET", scope = "RUN_AND_BUILD_TIME" },
  ] : []

  # The fallback apps join only when they have a DSN, so an empty variable adds nothing.
  sentry_effective_dsns = merge(
    { for app, dsn in local.sentry_fallback_dsns : app => dsn if trimspace(dsn) != "" },
    local.sentry_dsns,
  )
  sentry_effective_app_config = merge(
    { for app, cfg in local.sentry_fallback_app_config : app => cfg if trimspace(local.sentry_fallback_dsns[app]) != "" },
    local.sentry_app_config,
  )

  _sentry_env_configured = {
    for app, cfg in local.sentry_effective_app_config : app => concat(
      local.sentry_common_env,
      local.sentry_build_env,
      lookup(local.sentry_dsn_env_keys, app, null) != null && lookup(local.sentry_effective_dsns, app, "") != "" ? [
        { key = local.sentry_dsn_env_keys[app], value = local.sentry_effective_dsns[app], type = "SECRET", scope = "RUN_TIME" },
      ] : [],
      lookup(local.sentry_next_public_dsn_keys, app, null) != null && lookup(local.sentry_dsns, app, "") != "" ? [
        { key = local.sentry_next_public_dsn_keys[app], value = local.sentry_dsns[app], type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "SENTRY_PROJECT", value = "lax-${local.environment}-${app}", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
      ] : [],
      [
        { key = "SENTRY_TRACES_SAMPLE_RATE", value = tostring(cfg.traces_sample_rate), type = "GENERAL", scope = "RUN_TIME" },
        { key = "SENTRY_PROFILES_SAMPLE_RATE", value = tostring(cfg.profiles_sample_rate), type = "GENERAL", scope = "RUN_TIME" },
      ],
      app == "worker" ? [
        { key = "SENTRY_MONITOR_SLUGS", value = local.sentry_cron_slugs, type = "GENERAL", scope = "RUN_TIME" },
      ] : [],
    )
  }

  sentry_env_for = {
    for app in ["web", "api", "auth", "ws", "worker", "art", "shop", "shop-api", "shop-identity", "account", "shop-admin"] : app =>
    lookup(local._sentry_env_configured, app, [])
  }
}
