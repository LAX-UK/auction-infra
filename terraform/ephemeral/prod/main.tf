locals {
  environment         = "prod"
  region              = "lon1"
  app_platform_region = "lon"
  redis_region        = "lon1"
  cookie_domain       = ".lax.bid"
  # Storefront hosts are trusted only once they are routed to this app (var.storefronts_public).
  cors_allowed_origins = join(",", concat(
    ["https://lax.bid", "https://api.lax.bid", "https://auth.lax.bid", "https://ws.lax.bid", "https://event.lax.bid", "https://${local.domain.account}"],
    var.storefronts_public ? ["https://${local.domain.shop}", "https://${local.domain.shop_admin}", "https://${local.domain.art}"] : [],
  ))
  oidc_issuer_url  = "https://auth.lax.bid"
  api_public_url   = "https://api.lax.bid"
  web_origin       = "https://lax.bid"
  event_origin     = "https://event.lax.bid"
  ws_public_url    = "wss://ws.lax.bid"
  media_public_url = "https://lax-media.lon1.cdn.digitaloceanspaces.com"
  cdn_public_url   = "https://cdn.lax.bid"
  cloudflare_proxy_cidrs = join(",", [
    "173.245.48.0/20",
    "103.21.244.0/22",
    "103.22.200.0/22",
    "103.31.4.0/22",
    "141.101.64.0/18",
    "108.162.192.0/18",
    "190.93.240.0/20",
    "188.114.96.0/20",
    "197.234.240.0/22",
    "198.41.128.0/17",
    "162.158.0.0/15",
    "104.16.0.0/13",
    "104.24.0.0/14",
    "172.64.0.0/13",
    "131.0.72.0/22",
    "2400:cb00::/32",
    "2606:4700::/32",
    "2803:f800::/32",
    "2405:b500::/32",
    "2405:8100::/32",
    "2a06:98c0::/29",
    "2c0f:f248::/32",
  ])

  # Production hosts registered in packages/identity-contracts/src/clients.ts.
  domain = {
    web        = "lax.bid"
    api        = "api.lax.bid"
    auth       = "auth.lax.bid"
    account    = "account.lax.bid"
    shop       = "shop.lax.art"
    shop_admin = "admin.shop.lax.art"
    art        = "www.thelax.art"
    ws         = "ws.lax.bid"
    event      = "event.lax.bid"
    media      = "media.lax.bid"
    gtm        = "gtm.lax.bid"
  }

  # Public product links shown by Bid and LAX Account. An unset product is omitted, so Shop and
  # lax.art stay unlinked until they are launched.
  storefront_link_env_web = var.storefronts_public ? [
    { key = "LAX_SHOP_STOREFRONT_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
    { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
  ] : []
  storefront_link_env_account = var.storefronts_public ? [
    { key = "LAX_SHOP_PUBLIC_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
    { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
  ] : []

  sgtm_endpoint_url = "https://${local.domain.gtm}"
}

resource "random_password" "better_auth_secret" {
  length  = 48
  special = false
}

# Persisted in TF state so List-Unsubscribe links remain valid across applies. Rotation requires
# a deliberate `terraform taint` of this resource (or supplying a new TF_VAR_email_unsubscribe_secret).
resource "random_password" "email_unsubscribe_secret" {
  length  = 48
  special = false
}

resource "random_password" "check_in_token_secret" {
  length  = 48
  special = false
}

resource "random_password" "identity_machine_secret" {
  length  = 48
  special = false
}

resource "random_password" "auth_metrics_token" {
  length  = 32
  special = false
}

resource "random_password" "oidc_bid_web_secret" {
  length  = 48
  special = false
}

resource "random_password" "oidc_shop_web_secret" {
  length  = 48
  special = false
}

resource "random_password" "oidc_shop_admin_secret" {
  length  = 48
  special = false
}

resource "random_password" "oidc_account_web_secret" {
  length  = 48
  special = false
}

resource "random_password" "oidc_art_web_secret" {
  length  = 48
  special = false
}

resource "random_id" "bid_bff_session_encryption_key" {
  byte_length = 32
}

resource "random_id" "shop_admin_session_encryption_key" {
  byte_length = 32
}

resource "random_id" "account_session_encryption_key" {
  byte_length = 32
}

resource "random_id" "shop_identity_token_encryption_key" {
  byte_length = 32
}

resource "random_password" "shop_api_metrics_token" {
  length  = 32
  special = false
}

resource "random_password" "shop_api_bff_token" {
  length  = 48
  special = false
}

resource "random_password" "shop_editorial_preview_secret" {
  length  = 48
  special = false
}

locals {
  effective_better_auth_secret       = var.better_auth_secret != "" ? var.better_auth_secret : random_password.better_auth_secret.result
  effective_check_in_token_secret    = var.check_in_token_secret != "" ? var.check_in_token_secret : random_password.check_in_token_secret.result
  effective_spaces_access_key_id     = var.spaces_access_key_id != "" ? var.spaces_access_key_id : "pending-media-spaces-access-key"
  effective_spaces_secret_key        = var.spaces_secret_access_key != "" ? var.spaces_secret_access_key : "pending-media-spaces-secret-key"
  effective_shopify_webhook_secret   = var.shopify_webhook_secret != "" ? var.shopify_webhook_secret : "pending-shopify-webhook-secret"
  effective_wordpress_secret         = var.wordpress_webhook_secret != "" ? var.wordpress_webhook_secret : "pending-wordpress-webhook-secret"
  effective_email_unsubscribe_secret = var.email_unsubscribe_secret != "" ? var.email_unsubscribe_secret : random_password.email_unsubscribe_secret.result

  rolling_image_tag       = var.app_image_tag != "" ? var.app_image_tag : local.environment
  shop_identity_image_tag = var.shop_identity_image_tag != "" ? var.shop_identity_image_tag : local.rolling_image_tag
  shop_image_tag          = var.shop_image_tag != "" ? var.shop_image_tag : local.rolling_image_tag
  shop_api_image_tag      = var.shop_api_image_tag != "" ? var.shop_api_image_tag : local.rolling_image_tag
  shop_admin_image_tag    = var.shop_admin_image_tag != "" ? var.shop_admin_image_tag : local.rolling_image_tag
  art_image_tag           = var.art_image_tag != "" ? var.art_image_tag : local.rolling_image_tag
  account_image_tag       = var.account_image_tag != "" ? var.account_image_tag : local.rolling_image_tag

  production_migration_env = var.production_migration_through != "" ? [
    { key = "PRODUCTION_MIGRATION_THROUGH", value = var.production_migration_through, type = "GENERAL", scope = "RUN_TIME" },
  ] : []

  strict_bid_eligibility_env = [
    { key = "STRICT_BID_ELIGIBILITY_ENABLED", value = tostring(var.strict_bid_eligibility_enabled), type = "GENERAL", scope = "RUN_TIME" },
  ]

  common_secret_env = [
    { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
    { key = "APP_ENV", value = "production", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
    { key = "LOG_LEVEL", value = "info", type = "GENERAL", scope = "RUN_TIME" },
    { key = "COOKIE_DOMAIN", value = local.cookie_domain, type = "GENERAL", scope = "RUN_TIME" },
    { key = "BETTER_AUTH_SECRET", value = local.effective_better_auth_secret, type = "SECRET", scope = "RUN_TIME" },
    { key = "GOOGLE_CLIENT_ID", value = var.google_client_id, type = "SECRET", scope = "RUN_TIME" },
    { key = "GOOGLE_CLIENT_SECRET", value = var.google_client_secret, type = "SECRET", scope = "RUN_TIME" },
    { key = "APPLE_CLIENT_ID", value = var.apple_client_id, type = "SECRET", scope = "RUN_TIME" },
    { key = "APPLE_CLIENT_SECRET", value = var.apple_client_secret, type = "SECRET", scope = "RUN_TIME" }
  ]

  # Email env shared by api / auth / worker. POSTMARK_SERVER_TOKEN is enforced by the app-side
  # superRefine when EMAIL_PROVIDER=postmark; the prod default IS postmark so the token MUST be supplied.
  email_common_env = [
    { key = "EMAIL_PROVIDER", value = var.email_provider, type = "GENERAL", scope = "RUN_TIME" },
    { key = "EMAIL_FROM", value = var.email_from, type = "GENERAL", scope = "RUN_TIME" },
    { key = "EMAIL_REPLY_TO", value = var.email_reply_to, type = "GENERAL", scope = "RUN_TIME" },
    { key = "POSTMARK_TRANSACTIONAL_STREAM", value = var.postmark_transactional_stream, type = "GENERAL", scope = "RUN_TIME" },
    { key = "POSTMARK_BROADCAST_STREAM", value = var.postmark_broadcast_stream, type = "GENERAL", scope = "RUN_TIME" },
    { key = "POSTMARK_SERVER_TOKEN", value = var.postmark_server_token, type = "SECRET", scope = "RUN_TIME" },
  ]

  # Twilio Verify — phone OTP for profile verification and phone sign-in (apps/api + apps/auth).
  # When enable_phone_verification=true, apps refuse to start without the Twilio credentials below.
  phone_verification_common_env = [
    { key = "ENABLE_PHONE_VERIFICATION", value = var.enable_phone_verification, type = "GENERAL", scope = "RUN_TIME" },
    { key = "TWILIO_ACCOUNT_SID", value = var.twilio_account_sid, type = "SECRET", scope = "RUN_TIME" },
    { key = "TWILIO_VERIFY_SERVICE_SID", value = var.twilio_verify_service_sid, type = "SECRET", scope = "RUN_TIME" },
    { key = "TWILIO_API_KEY_SID", value = var.twilio_api_key_sid, type = "SECRET", scope = "RUN_TIME" },
    { key = "TWILIO_API_KEY_SECRET", value = var.twilio_api_key_secret, type = "SECRET", scope = "RUN_TIME" },
  ]

  # Organisation module kill switch — must stay in sync with web-build/prod.env.
  org_module_hidden_env_web = var.org_module_hidden ? [
    { key = "NEXT_PUBLIC_FORCE_ORG_MODULE", value = "hidden", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
  ] : []
  org_module_hidden_env_api = var.org_module_hidden ? [
    { key = "FORCE_ORG_MODULE", value = "hidden", type = "GENERAL", scope = "RUN_TIME" },
  ] : []
}

resource "random_password" "auth_app" {
  length  = 32
  special = true
}

resource "random_password" "api_app" {
  length  = 32
  special = true
}

resource "random_password" "shop_app" {
  length  = 32
  special = true
}

resource "random_password" "worker_app" {
  length  = 32
  special = true
}

module "postgres" {
  source        = "../../modules/postgres-cluster"
  name          = "lax-${local.environment}-postgres"
  environment   = local.environment
  region        = local.region
  size          = "db-s-2vcpu-4gb"
  node_count    = 2
  database_name = "auction"
}

module "redis" {
  source          = "../../modules/redis-cluster"
  name            = "lax-${local.environment}-redis"
  environment     = local.environment
  region          = local.redis_region
  size            = "db-s-1vcpu-2gb"
  node_count      = 2
  eviction_policy = "noeviction"
}

provider "postgresql" {
  host            = module.postgres.host
  port            = module.postgres.port
  database        = module.postgres.database_name
  username        = "doadmin"
  password        = nonsensitive(regex("doadmin:([^@]+)@", module.postgres.owner_uri)[0])
  sslmode         = "require"
  connect_timeout = 15
  superuser       = false
}

module "postgres_rbac" {
  source             = "../../modules/postgres-rbac"
  database_url_owner = module.postgres.owner_uri
  database_name      = module.postgres.database_name
  roles = {
    auth_app   = { password = random_password.auth_app.result }
    api_app    = { password = random_password.api_app.result }
    shop_app   = { password = random_password.shop_app.result, default_table_privileges = false, default_sequence_privileges = false }
    worker_app = { password = random_password.worker_app.result }
  }
}

locals {
  zoho_crm_oauth_configured    = trimspace(var.zoho_refresh_token) != "" && trimspace(var.zoho_client_id) != "" && trimspace(var.zoho_client_secret) != ""
  zoho_crm_sync_mode           = local.zoho_crm_oauth_configured ? var.zoho_crm_sync_mode : "off"
  zoho_crm_enabled_event_types = local.zoho_crm_oauth_configured ? var.zoho_crm_enabled_event_types : ""
  # Guards against production OAuth credentials pointing at a sandbox org.
  zoho_crm_org_env = local.zoho_crm_oauth_configured ? [
    { key = "ZOHO_CRM_EXPECTED_ORG_TYPE", value = "production", type = "GENERAL", scope = "RUN_TIME" },
  ] : []

  database_url_auth   = "postgresql://auth_app:${urlencode(random_password.auth_app.result)}@${module.postgres.host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  database_url_api    = "postgresql://api_app:${urlencode(random_password.api_app.result)}@${module.postgres.host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  database_url_shop   = "postgresql://shop_app:${urlencode(random_password.shop_app.result)}@${module.postgres.host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  database_url_worker = "postgresql://worker_app:${urlencode(random_password.worker_app.result)}@${module.postgres.host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  auth_sentry_env = [
    for item in local.sentry_env_for["auth"] :
    item if !contains(["SENTRY_AUTH_TOKEN", "SENTRY_ORG"], item.key)
  ]

  components = [
    {
      name            = "web"
      kind            = "service"
      source_dir      = "/"
      dockerfile_path = "apps/web/Dockerfile"
      # web is prebuilt in CI (build args from web-build/prod.env) and pushed
      # to DOCR, so it inherits var.app_deploy_source like the other components.
      # The NEXT_PUBLIC_* env entries below now act as RUN_TIME values.
      http_port         = 3000
      instance_size     = "professional-xs"
      instance_count    = 2
      health_check_path = "/api/health"
      domain            = local.domain.web
      primary_domain    = true
      env = concat(local.common_secret_env, local.sentry_env_for["web"], local.org_module_hidden_env_web, local.strict_bid_eligibility_env, local.storefront_link_env_web, [
        { key = "NEXT_PUBLIC_API_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_AUTH_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_WS_URL", value = local.ws_public_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_MEDIA_BASE_URL", value = local.media_public_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_ENGLISH_ONLY_AUCTIONS", value = "true", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_GTM_ID", value = var.next_public_gtm_id, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_GA4_MEASUREMENT_ID", value = var.next_public_ga4_measurement_id, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_MARKETING_ATTRIBUTION_ENABLED", value = var.next_public_marketing_attribution_enabled, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "INTERNAL_API_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "PLATFORM_CATALOG_LEGAL_ENTITY_ID", value = "30000000-0000-4000-9000-000000000001", type = "GENERAL", scope = "RUN_TIME" },
        { key = "NEXT_PUBLIC_WEB_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_COOKIE_DOMAIN", value = local.cookie_domain, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_TURNSTILE_SITE_KEY", value = var.turnstile_site_key, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "CSP_ENFORCE", value = var.csp_enforce, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_CSP_REPORT_URI", value = var.next_public_csp_report_uri, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_SITE_URL", value = local.web_origin, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_BID_WEB", value = random_password.oidc_bid_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "BID_BFF_SESSION_ENCRYPTION_KEY", value = random_id.bid_bff_session_encryption_key.b64_url, type = "SECRET", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = module.redis.uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "SILENT_SSO_ENABLED", value = "true", type = "GENERAL", scope = "RUN_TIME" },
        { key = "KYC_ONBOARDING_ENABLED", value = tostring(var.kyc_onboarding_enabled), type = "GENERAL", scope = "RUN_TIME" },
        { key = "FULL_BUYER_ONBOARDING_ENABLED", value = tostring(var.full_buyer_onboarding_enabled), type = "GENERAL", scope = "RUN_TIME" },
        { key = "MARKETING_PROMPTS_ENABLED", value = tostring(var.marketing_prompts_enabled), type = "GENERAL", scope = "RUN_TIME" },
      ])
    },
    {
      name              = "api"
      kind              = "service"
      source_dir        = "/"
      dockerfile_path   = "apps/api/Dockerfile"
      http_port         = 3001
      instance_size     = "professional-xs"
      instance_count    = 2
      health_check_path = "/health/live"
      domain            = local.domain.api
      primary_domain    = false
      env = concat(local.common_secret_env, local.email_common_env, local.phone_verification_common_env, local.sentry_env_for["api"], local.org_module_hidden_env_api, local.strict_bid_eligibility_env, [
        { key = "DATABASE_URL", value = local.database_url_api, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_API", value = local.database_url_api, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_AUTH", value = local.database_url_auth, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_POOL_MAX", value = "8", type = "GENERAL", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = module.redis.uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "API_PUBLIC_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "WEB_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "WEB_ORIGINS", value = local.cors_allowed_origins, type = "GENERAL", scope = "RUN_TIME" },
        { key = "IDENTITY_MACHINE_CLIENT_ID", value = "auth-service", type = "GENERAL", scope = "RUN_TIME" },
        { key = "IDENTITY_MACHINE_CLIENT_SECRET", value = random_password.identity_machine_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "STORAGE_DRIVER", value = "s3", type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_BUCKET", value = "lax-media", type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_REGION", value = local.region, type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_ENDPOINT", value = "https://${local.region}.digitaloceanspaces.com", type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_PUBLIC_BASE_URL", value = local.media_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_ACCESS_KEY_ID", value = local.effective_spaces_access_key_id, type = "SECRET", scope = "RUN_TIME" },
        { key = "S3_SECRET_ACCESS_KEY", value = local.effective_spaces_secret_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOPIFY_WEBHOOK_SECRET", value = local.effective_shopify_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "WORDPRESS_WEBHOOK_SECRET", value = local.effective_wordpress_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "POSTMARK_WEBHOOK_BASIC_AUTH", value = var.postmark_webhook_basic_auth, type = "SECRET", scope = "RUN_TIME" },
        { key = "BREVO_WEBHOOK_SECRET", value = var.brevo_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "EMAIL_UNSUBSCRIBE_SECRET", value = local.effective_email_unsubscribe_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "REQUIRE_EMAIL_VERIFICATION", value = var.require_email_verification, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ENABLE_WHATSAPP_CHANNEL", value = var.enable_whatsapp_channel, type = "GENERAL", scope = "RUN_TIME" },
        { key = "VAPID_PUBLIC_KEY", value = var.vapid_public_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VAPID_PRIVATE_KEY", value = var.vapid_private_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VAPID_SUBJECT", value = var.vapid_subject, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ENGLISH_ONLY_AUCTIONS", value = "true", type = "GENERAL", scope = "RUN_TIME" },
        { key = "ENABLE_BULL_BOARD", value = "true", type = "GENERAL", scope = "RUN_TIME" },
        { key = "PLATFORM_CATALOG_LEGAL_ENTITY_ID", value = "30000000-0000-4000-9000-000000000001", type = "GENERAL", scope = "RUN_TIME" },
        { key = "STRIPE_SECRET_KEY", value = var.stripe_secret_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "STRIPE_PUBLISHABLE_KEY", value = var.stripe_publishable_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VERIFF_API_KEY", value = var.veriff_api_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VERIFF_SHARED_SECRET", value = var.veriff_shared_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "VERIFF_API_BASE_URL", value = var.veriff_api_base_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "STRIPE_CONNECT_WEBHOOK_SECRET", value = var.stripe_connect_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "STRIPE_TRANSFERS_WEBHOOK_SECRET", value = var.stripe_transfers_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "STRIPE_PAYMENTS_WEBHOOK_SECRET", value = var.stripe_payments_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "CRON_INTERNAL_SECRET", value = var.cron_internal_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "KYC_THRESHOLD_AMOUNT", value = var.kyc_threshold_amount, type = "GENERAL", scope = "RUN_TIME" },
        { key = "KYC_THRESHOLD_CURRENCY", value = var.kyc_threshold_currency, type = "GENERAL", scope = "RUN_TIME" },
        { key = "CHECK_IN_TOKEN_SECRET", value = local.effective_check_in_token_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "INVITE_EMAIL_FROM", value = var.invite_email_from, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OPS_SUPPORT_EMAIL", value = var.ops_support_email, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OPS_ONCALL_EMAIL", value = var.ops_oncall_email, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_CLIENT_ID", value = var.xero_client_id, type = "SECRET", scope = "RUN_TIME" },
        { key = "XERO_CLIENT_SECRET", value = var.xero_client_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "XERO_REDIRECT_URI", value = var.xero_redirect_uri, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_WEBHOOK_KEY", value = var.xero_webhook_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "XERO_DEFAULT_REVENUE_ACCOUNT_CODE", value = var.xero_default_revenue_account_code, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_DEFAULT_TAX_TYPE", value = var.xero_default_tax_type, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_INVOICE_DUE_DAYS", value = var.xero_invoice_due_days, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_INVOICE_BLOCKING", value = var.xero_invoice_blocking, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_POST_CONNECT_WEB_REDIRECT", value = var.xero_post_connect_web_redirect, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_USE_LEGAL_ENTITY_CONTACT", value = var.xero_use_legal_entity_contact, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_PAYOUT_BILL_ACCOUNT_CODE", value = var.xero_payout_bill_account_code, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_SYNC_ENABLED", value = var.atg_sync_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_WHITE_LABEL_BASE_URL", value = var.atg_white_label_base_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "AUTH_DEK_KEY", value = var.auth_dek_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "TURNSTILE_SECRET_KEY", value = var.turnstile_secret_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VERIFY_ORIGIN", value = var.verify_origin, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SSR_TRUSTED_ORIGINS", value = var.ssr_trusted_origins, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SGTM_ENDPOINT_URL", value = local.sgtm_endpoint_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "META_PIXEL_ID", value = var.meta_pixel_id, type = "SECRET", scope = "RUN_TIME" },
        { key = "META_CAPI_ACCESS_TOKEN", value = var.meta_capi_access_token, type = "SECRET", scope = "RUN_TIME" },
        { key = "META_CAPI_TEST_EVENT_CODE", value = var.meta_capi_test_event_code, type = "SECRET", scope = "RUN_TIME" },
        { key = "GA4_MEASUREMENT_ID", value = var.ga4_measurement_id, type = "GENERAL", scope = "RUN_TIME" },
        { key = "MARKETING_ATTRIBUTION_ENABLED", value = var.marketing_attribution_enabled, type = "GENERAL", scope = "RUN_TIME" }
      ])
    },
    {
      name            = "auth"
      kind            = "service"
      source_dir      = "/"
      dockerfile_path = "apps/auth/Dockerfile"
      http_port       = 3003
      instance_size   = "professional-xs"
      instance_count  = 2
      # Traffic is admitted only once the issuer, its database and Redis are ready.
      health_check_path                  = "/health/ready"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 15
      domain                             = local.domain.auth
      primary_domain                     = false
      env = concat(local.common_secret_env, local.email_common_env, local.phone_verification_common_env, local.auth_sentry_env, [
        { key = "DATABASE_URL", value = local.database_url_auth, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_AUTH", value = local.database_url_auth, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        # Required: apps/auth uses Redis to push BullMQ jobs from the Better Auth send-verification /
        # send-reset-password / databaseHooks.user.create.after hooks via IEmailService.enqueue().
        { key = "DATABASE_POOL_MAX", value = "8", type = "GENERAL", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = module.redis.uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "API_INTERNAL_BASE_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        # Account deletion asks LAX Shop for blockers (open orders, unpaid payouts) before it proceeds.
        { key = "SHOP_API_INTERNAL_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "API_PUBLIC_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "WEB_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_ORIGIN", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_ADMIN_ORIGIN", value = "https://${local.domain.shop_admin}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ACCOUNT_ORIGIN", value = "https://${local.domain.account}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ART_ORIGIN", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "WEB_ORIGINS", value = local.cors_allowed_origins, type = "GENERAL", scope = "RUN_TIME" },
        # App Platform connects through private 10.x ingress addresses. Trust only that boundary
        # so the issuer can use DigitalOcean's forwarded client chain for shared rate-limit keys.
        { key = "AUTH_TRUSTED_PROXY_CIDRS", value = "10.0.0.0/8", type = "GENERAL", scope = "RUN_TIME" },
        { key = "AUTH_TRUSTED_CLOUDFLARE_PROXY_CIDRS", value = local.cloudflare_proxy_cidrs, type = "GENERAL", scope = "RUN_TIME" },
        { key = "IDENTITY_MACHINE_CLIENT_ID", value = "auth-service", type = "GENERAL", scope = "RUN_TIME" },
        { key = "IDENTITY_MACHINE_CLIENT_SECRET", value = random_password.identity_machine_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "METRICS_TOKEN", value = random_password.auth_metrics_token.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "SSF_DELIVERY_ENABLED", value = var.enable_auth_ssf_delivery, type = "GENERAL", scope = "RUN_TIME" },
        { key = "APPLE_DOMAIN_ASSOCIATION", value = var.apple_domain_association, type = "SECRET", scope = "RUN_TIME" },
        { key = "REQUIRE_EMAIL_VERIFICATION", value = var.require_email_verification, type = "GENERAL", scope = "RUN_TIME" },
        { key = "AUTH_DEK_KEY", value = var.auth_dek_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VERIFY_ORIGIN", value = var.verify_origin, type = "GENERAL", scope = "RUN_TIME" },
        { key = "TURNSTILE_SITE_KEY", value = var.turnstile_site_key, type = "GENERAL", scope = "RUN_TIME" },
        { key = "TURNSTILE_SECRET_KEY", value = var.turnstile_secret_key, type = "SECRET", scope = "RUN_TIME" }
      ])
    },
    {
      name              = "ws"
      kind              = "service"
      source_dir        = "/"
      dockerfile_path   = "apps/ws/Dockerfile"
      http_port         = 3002
      instance_size     = "professional-xs"
      instance_count    = 3
      health_check_path = "/health/live"
      domain            = local.domain.ws
      primary_domain    = false
      env = concat(
        [
          { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
          { key = "APP_ENV", value = "production", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
          { key = "REDIS_URL", value = module.redis.uri, type = "SECRET", scope = "RUN_TIME" },
          { key = "API_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
          { key = "OIDC_ISSUER", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
          { key = "JWKS_URL", value = "${local.oidc_issuer_url}/.well-known/jwks.json", type = "GENERAL", scope = "RUN_TIME" },
          { key = "CORS_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_TIME" },
          { key = "LEGACY_WS_COOKIE_RELAY", value = "false", type = "GENERAL", scope = "RUN_TIME" },
        ],
        local.sentry_env_for["ws"],
      )
    },
    {
      name              = "event"
      kind              = "service"
      source_dir        = "/"
      dockerfile_path   = "apps/event/Dockerfile"
      http_port         = 80
      instance_size     = "professional-xs"
      instance_count    = 2
      health_check_path = "/"
      domain            = local.domain.event
      primary_domain    = false
      env = [
        { key = "VITE_API_BASE", value = local.api_public_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "VITE_WEB_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "VITE_EVENT_ORIGIN", value = local.event_origin, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "VITE_CDN_BASE", value = local.cdn_public_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
      ]
    },
    {
      name            = "clamav"
      kind            = "service"
      source_dir      = "/"
      dockerfile_path = "apps/clamav/Dockerfile"
      # 4 GiB dedicated (~$49/mo). ClamAV holds the full signature DB in RAM (~1.5-2 GB)
      # and briefly doubles it during a reload; 2 GB risks OOM.
      instance_size                      = "apps-d-1vcpu-4gb"
      instance_count                     = 1
      internal_ports                     = [9000]
      health_check_path                  = "/"
      health_check_initial_delay_seconds = 180
      health_check_period_seconds        = 30
      env                                = []
    },
    # Storefront and LAX Account components. Pool sizes keep the cluster total at 57 of the
    # ~97 usable connections on db-s-2vcpu-4gb: api 8x2, auth 8x2, worker 8, shop-api 6,
    # shop-identity 3, art-identity 3, migrate default 5.
    {
      name                               = "shop-identity"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/shop-identity/Dockerfile"
      image_repository                   = "lax-prod-shop-identity"
      image_tag                          = local.shop_identity_image_tag
      http_port                          = 3010
      instance_size                      = "professional-xs"
      instance_count                     = 1
      health_check_path                  = "/health/ready"
      health_check_initial_delay_seconds = 30
      health_check_period_seconds        = 10
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "DATABASE_URL", value = local.database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_SHOP", value = local.database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_POOL_MAX", value = "3", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_ID", value = "lax-shop-web", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET", value = random_password.oidc_shop_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_REDIRECT_URI", value = "https://${local.domain.shop}/auth/callback", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_POST_LOGOUT_REDIRECT_URI", value = "https://${local.domain.shop}/signed-out", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_SUCCESS_REDIRECT_URI", value = "/account", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_STOREFRONT_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_BFF_TOKEN", value = random_password.shop_api_bff_token.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_IDENTITY_TOKEN_ENCRYPTION_KEY", value = random_id.shop_identity_token_encryption_key.b64_url, type = "SECRET", scope = "RUN_TIME" },
      ], local.sentry_env_for["shop-identity"])
    },
    {
      name                               = "art-identity"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/shop-identity/Dockerfile"
      image_repository                   = "lax-prod-shop-identity"
      image_tag                          = local.shop_identity_image_tag
      http_port                          = 3010
      instance_size                      = "professional-xs"
      instance_count                     = 1
      health_check_path                  = "/health/ready"
      health_check_initial_delay_seconds = 30
      health_check_period_seconds        = 10
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "DATABASE_URL", value = local.database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_SHOP", value = local.database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_POOL_MAX", value = "3", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_ID", value = "lax-art-web", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET", value = random_password.oidc_art_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_REDIRECT_URI", value = "https://${local.domain.art}/auth/callback", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_POST_LOGOUT_REDIRECT_URI", value = "https://${local.domain.art}/", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_SUCCESS_REDIRECT_URI", value = "/account", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_STOREFRONT_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_BFF_TOKEN", value = random_password.shop_api_bff_token.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_IDENTITY_TOKEN_ENCRYPTION_KEY", value = random_id.shop_identity_token_encryption_key.b64_url, type = "SECRET", scope = "RUN_TIME" },
      ], local.sentry_env_for["shop-identity"])
    },
    {
      name                               = "shop-api"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/shop-api/Dockerfile"
      image_repository                   = "lax-prod-shop-api"
      image_tag                          = local.shop_api_image_tag
      http_port                          = 3011
      instance_size                      = "professional-xs"
      instance_count                     = 1
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 30
      health_check_period_seconds        = 10
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "APP_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "PORT", value = "3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "DATABASE_URL_SHOP", value = local.database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_POOL_MAX", value = "6", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_PUBLIC_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_STOREFRONT_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_BFF_TOKEN", value = random_password.shop_api_bff_token.result, type = "SECRET", scope = "RUN_TIME" },
        # Verifies the identity service's machine token on the internal deletion-eligibility route.
        { key = "IDENTITY_MACHINE_CLIENT_ID", value = "auth-service", type = "GENERAL", scope = "RUN_TIME" },
        { key = "IDENTITY_MACHINE_CLIENT_SECRET", value = random_password.identity_machine_secret.result, type = "SECRET", scope = "RUN_TIME" },
        # Stripe is required only once the storefronts are public; until then shop-api starts
        # without it and keeps checkout, refunds and Connect payouts disabled.
        { key = "SHOP_REQUIRE_STRIPE", value = tostring(var.storefronts_public), type = "GENERAL", scope = "RUN_TIME" },
        { key = "STRIPE_SECRET_KEY", value = var.stripe_shop_secret_key, type = "SECRET", scope = "RUN_TIME" },
        {
          key   = "STRIPE_PUBLISHABLE_KEY"
          value = var.stripe_shop_publishable_key != "" ? var.stripe_shop_publishable_key : var.stripe_publishable_key
          type  = "GENERAL"
          scope = "RUN_TIME"
        },
        { key = "STRIPE_WEBHOOK_SECRET", value = var.stripe_shop_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "STRIPE_SHOP_CONNECT_WEBHOOK_SECRET", value = var.stripe_shop_connect_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "STRIPE_SHOP_CONNECT_PLATFORM_KEY", value = var.stripe_shop_connect_platform_key, type = "GENERAL", scope = "RUN_TIME" },
        { key = "METRICS_TOKEN", value = random_password.shop_api_metrics_token.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_PORTAL_OWNERSHIP_ENABLED", value = var.shop_portal_ownership_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_ADMIN_ENABLED", value = var.shop_admin_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_PAYOUTS_ENABLED", value = var.shop_payouts_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_CONNECT_TRANSFERS_ENABLED", value = var.shop_connect_transfers_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_THIRD_PARTY_ENABLED", value = var.shop_third_party_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_ORIGINALS_ENABLED", value = var.shop_originals_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_MERCHANDISE_ENABLED", value = var.shop_merchandise_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_EDITORIAL_ENABLED", value = var.shop_editorial_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_EDITORIAL_PREVIEW_SECRET", value = random_password.shop_editorial_preview_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "S3_BUCKET", value = "lax-media", type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_REGION", value = local.region, type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_ENDPOINT", value = "https://${local.region}.digitaloceanspaces.com", type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_ACCESS_KEY_ID", value = local.effective_spaces_access_key_id, type = "SECRET", scope = "RUN_TIME" },
        { key = "S3_SECRET_ACCESS_KEY", value = local.effective_spaces_secret_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_MEDIA_PUBLIC_BASE_URL", value = local.media_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_OPS_ALERT_EMAIL", value = var.shop_ops_alert_email, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_OPS_FINANCE_CLI_ENABLED", value = "true", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_VAT_STANDARD_RATE_BP", value = var.shop_vat_standard_rate_bp, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_CANCELLATION_DAYS_AFTER_POSSESSION", value = var.shop_cancellation_days_after_possession, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_PERSONALISED_GOODS_CANCELLATION_EXEMPT", value = var.shop_personalised_goods_cancellation_exempt, type = "GENERAL", scope = "RUN_TIME" },
      ], local.sentry_env_for["shop-api"])
    },
    {
      name                               = "shop-admin"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/shop-admin/Dockerfile"
      image_repository                   = "lax-prod-shop-admin"
      image_tag                          = local.shop_admin_image_tag
      http_port                          = 3030
      instance_size                      = "professional-xs"
      instance_count                     = 1
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 10
      domain                             = var.storefronts_public ? local.domain.shop_admin : null
      env = [
        # The staff product switcher asks Bid which tools the signed-in person may open.
        { key = "BID_API_INTERNAL_BASE_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_ID", value = "lax-shop-admin", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_SHOP_ADMIN", value = random_password.oidc_shop_admin_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_API_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = module.redis.uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_ADMIN_PUBLIC_ORIGIN", value = "https://${local.domain.shop_admin}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_ADMIN_SESSION_ENCRYPTION_KEY", value = random_id.shop_admin_session_encryption_key.b64_url, type = "SECRET", scope = "RUN_TIME" },
        { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_SHOP_STOREFRONT_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
      ]
    },
    {
      name                               = "account"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/account/Dockerfile"
      image_repository                   = "lax-prod-account"
      image_tag                          = local.account_image_tag
      http_port                          = 3040
      instance_size                      = "professional-xs"
      instance_count                     = 2
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 10
      domain                             = local.domain.account
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_ID", value = "lax-account-web", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_ACCOUNT_WEB", value = random_password.oidc_account_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "LAX_ACCOUNT_PUBLIC_ORIGIN", value = "https://${local.domain.account}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_BID_PUBLIC_URL", value = "https://${local.domain.web}", type = "GENERAL", scope = "RUN_TIME" },
        # Read-only portfolio: Account exchanges for lax.portfolio.read tokens and reads each product.
        { key = "LAX_BID_API_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_SHOP_API_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = module.redis.uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "LAX_ACCOUNT_SESSION_ENCRYPTION_KEY", value = random_id.account_session_encryption_key.b64_url, type = "SECRET", scope = "RUN_TIME" },
      ], local.storefront_link_env_account)
    },
    {
      name                               = "shop"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/shop/Dockerfile"
      image_repository                   = "lax-prod-shop"
      image_tag                          = local.shop_image_tag
      http_port                          = 3020
      instance_size                      = "professional-xs"
      instance_count                     = 1
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 10
      domain                             = var.storefronts_public ? local.domain.shop : null
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "NODE_OPTIONS", value = "--max-old-space-size=768", type = "GENERAL", scope = "RUN_TIME" },
        # Public shop origin: ingress routes auth/commerce BFF paths to shop-identity on this host.
        { key = "SHOP_IDENTITY_BASE_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_IDENTITY_INTERNAL_BASE_URL", value = "http://shop-identity:3010", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "IDENTITY_PUBLIC_BASE_URL", value = "https://${local.domain.auth}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_BID_PUBLIC_URL", value = "https://${local.domain.web}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "WEB_ORIGIN", value = "https://${local.domain.web}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SILENT_SSO_ENABLED", value = "true", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_SHOP_STOREFRONT_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_PAYOUTS_ENABLED", value = var.shop_payouts_enabled, type = "GENERAL", scope = "RUN_TIME" },
      ], local.sentry_env_for["shop"])
    },
    {
      name                               = "art"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/art/Dockerfile"
      image_repository                   = "lax-prod-art"
      image_tag                          = local.art_image_tag
      http_port                          = 3050
      instance_size                      = "professional-xs"
      instance_count                     = 1
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 10
      domain                             = var.storefronts_public ? local.domain.art : null
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "NODE_OPTIONS", value = "--max-old-space-size=768", type = "GENERAL", scope = "RUN_TIME" },
        # Names must match apps/art/src/env.server.ts (ART_IDENTITY_*), not the Shop storefront's SHOP_IDENTITY_*.
        { key = "ART_IDENTITY_BASE_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "ART_IDENTITY_INTERNAL_BASE_URL", value = "http://art-identity:3010", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "IDENTITY_PUBLIC_BASE_URL", value = "https://${local.domain.auth}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_SHOP_STOREFRONT_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_BID_PUBLIC_URL", value = "https://${local.domain.web}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "WEB_ORIGIN", value = "https://${local.domain.web}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_PAYOUTS_ENABLED", value = var.shop_payouts_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ART_EDITORIAL_ENABLED", value = var.art_editorial_enabled, type = "GENERAL", scope = "RUN_TIME" },
      ], local.sentry_env_for["art"])
    },
    {
      name            = "worker"
      kind            = "worker"
      source_dir      = "/"
      dockerfile_path = "apps/worker/Dockerfile"
      instance_size   = "professional-xs"
      instance_count  = 1
      env = concat(local.email_common_env, local.sentry_env_for["worker"], local.strict_bid_eligibility_env, local.zoho_crm_org_env, [
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "APP_ENV", value = "production", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "DATABASE_URL", value = local.database_url_worker, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_WORKER", value = local.database_url_worker, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_POOL_MAX", value = "8", type = "GENERAL", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = module.redis.uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "LOG_LEVEL", value = "info", type = "GENERAL", scope = "RUN_TIME" },
        { key = "STORAGE_DRIVER", value = "s3", type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_BUCKET", value = "lax-media", type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_REGION", value = local.region, type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_ENDPOINT", value = "https://${local.region}.digitaloceanspaces.com", type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_PUBLIC_BASE_URL", value = local.media_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "S3_ACCESS_KEY_ID", value = local.effective_spaces_access_key_id, type = "SECRET", scope = "RUN_TIME" },
        { key = "S3_SECRET_ACCESS_KEY", value = local.effective_spaces_secret_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "ZOHO_CAMPAIGNS_API_KEY", value = var.zoho_campaigns_api_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "ZOHO_CAMPAIGNS_LIST_KEY", value = var.zoho_campaigns_list_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "ZOHO_CLIENT_ID", value = var.zoho_client_id, type = "SECRET", scope = "RUN_TIME" },
        { key = "ZOHO_CLIENT_SECRET", value = var.zoho_client_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "ZOHO_REFRESH_TOKEN", value = var.zoho_refresh_token, type = "SECRET", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_API_HOST", value = "https://www.zohoapis.eu", type = "GENERAL", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_SYNC_MODE", value = local.zoho_crm_sync_mode, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_ENABLED_EVENT_TYPES", value = local.zoho_crm_enabled_event_types, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_AUCTION_PIPELINE", value = var.zoho_crm_auction_pipeline, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_DEAL_STAGE_LOT_WON", value = var.zoho_crm_deal_stage_lot_won, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_DEAL_STAGE_PAYMENT_CAPTURED", value = var.zoho_crm_deal_stage_payment_captured, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_DEAL_STAGE_PAYMENT_REFUNDED", value = var.zoho_crm_deal_stage_payment_refunded, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_DEAL_STAGE_SHOP_PAID", value = var.zoho_crm_deal_stage_shop_paid, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_LEAD_CONVERSION_ENABLED", value = var.zoho_crm_lead_conversion_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ZOHO_CRM_UPSERT_TRIGGER", value = "[]", type = "GENERAL", scope = "RUN_TIME" },
        { key = "MARKETING_CONTACT_SYNC_PROVIDER", value = "brevo", type = "GENERAL", scope = "RUN_TIME" },
        { key = "BREVO_API_KEY", value = var.brevo_api_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "BREVO_LIST_ID", value = var.brevo_list_id, type = "GENERAL", scope = "RUN_TIME" },
        { key = "CRON_INTERNAL_SECRET", value = var.cron_internal_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "ADMIN_EMAIL_ADDRESS", value = var.admin_email_address, type = "GENERAL", scope = "RUN_TIME" },
        { key = "API_INTERNAL_BASE_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "API_PUBLIC_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "WEB_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SGTM_ENDPOINT_URL", value = local.sgtm_endpoint_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "META_PIXEL_ID", value = var.meta_pixel_id, type = "SECRET", scope = "RUN_TIME" },
        { key = "META_CAPI_ACCESS_TOKEN", value = var.meta_capi_access_token, type = "SECRET", scope = "RUN_TIME" },
        { key = "META_CAPI_TEST_EVENT_CODE", value = var.meta_capi_test_event_code, type = "SECRET", scope = "RUN_TIME" },
        { key = "GA4_MEASUREMENT_ID", value = var.ga4_measurement_id, type = "GENERAL", scope = "RUN_TIME" },
        { key = "MARKETING_EVENT_WORKER_CONCURRENCY", value = "5", type = "GENERAL", scope = "RUN_TIME" },
        { key = "CLAMAV_URL", value = "http://clamav:9000", type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_SYNC_ENABLED", value = var.atg_sync_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_API_BASE_URL", value = var.atg_api_base_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_API_USERNAME", value = var.atg_api_username, type = "SECRET", scope = "RUN_TIME" },
        { key = "ATG_API_PASSWORD", value = var.atg_api_password, type = "SECRET", scope = "RUN_TIME" },
        { key = "ATG_CLIENT_ID", value = var.atg_client_id, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_PLATFORM_CODE", value = var.atg_platform_code, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_INCREMENT_SET_ID", value = var.atg_increment_set_id, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_DEFAULT_CATEGORY", value = var.atg_default_category, type = "GENERAL", scope = "RUN_TIME" },
      ])
    },
    {
      name            = "migrate"
      kind            = "job"
      source_dir      = "/"
      dockerfile_path = "docker/migrate.Dockerfile"
      # migrate-prod.js applies the staged production ceiling and re-applies role grants;
      # configure-oidc-clients.js then registers every OIDC client from the shared registry.
      run_command    = "sh -ceu 'node packages/db/dist/migrate-prod.js && node packages/db/dist/scripts/configure-oidc-clients.js'"
      instance_size  = "professional-xs"
      instance_count = 1
      env = concat([
        { key = "DATABASE_URL_OWNER", value = module.postgres.owner_uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "AUTH_APP_DB_PASSWORD", value = random_password.auth_app.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "API_APP_DB_PASSWORD", value = random_password.api_app.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_APP_DB_PASSWORD", value = random_password.shop_app.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "WORKER_APP_DB_PASSWORD", value = random_password.worker_app.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "APP_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_BID_WEB", value = random_password.oidc_bid_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_SHOP_WEB", value = random_password.oidc_shop_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_SHOP_ADMIN", value = random_password.oidc_shop_admin_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_ACCOUNT_WEB", value = random_password.oidc_account_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_ART_WEB", value = random_password.oidc_art_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
      ], local.production_migration_env)
    }
  ]
}

module "app" {
  source               = "../../modules/digitalocean-app"
  name                 = "lax-${local.environment}-app"
  environment          = local.environment
  region               = local.app_platform_region
  repository_clone_url = var.repository_clone_url
  branch               = var.app_git_branch
  deploy_source        = var.app_deploy_source
  image_tag            = var.app_image_tag
  docr_registry_name   = var.docr_registry_name
  components           = local.components
  path_routes = concat([
    {
      authority   = local.domain.web
      path_prefix = "/q"
      component   = "api"
    },
  ], var.storefronts_public ? local.storefront_path_routes : [])
  depends_on = [module.postgres_rbac]
}

locals {
  # Storefront ingress, attached with the storefront domains when var.storefronts_public is true.
  storefront_path_routes = concat([
    {
      authority   = local.domain.shop
      path_prefix = "/webhooks"
      component   = "shop-api"
    },
  ], module.shop_identity_routes.path_routes, module.art_identity_routes.path_routes)
}

module "shop_identity_routes" {
  source    = "../../modules/storefront-identity-routes"
  authority = local.domain.shop
  component = "shop-identity"
}

module "art_identity_routes" {
  source    = "../../modules/storefront-identity-routes"
  authority = local.domain.art
  component = "art-identity"
}

module "monitoring" {
  source              = "../../modules/monitoring"
  environment         = local.environment
  alert_email         = var.ops_alert_email
  postgres_cluster_id = module.postgres.id
  redis_cluster_id    = module.redis.id
  depends_on          = [module.app]
  uptime_targets = merge({
    web     = "https://${local.domain.web}/"
    api     = "https://${local.domain.api}/health/live"
    auth    = "https://${local.domain.auth}/health/live"
    account = "https://${local.domain.account}/health/live"
    ws      = "https://${local.domain.ws}/health/live"
    event   = "https://${local.domain.event}/"
    gtm     = "https://${local.domain.gtm}/healthy"
    }, var.storefronts_public ? {
    shop       = "https://${local.domain.shop}/health/ready"
    art        = "https://${local.domain.art}/health/live"
    shop_admin = "https://${local.domain.shop_admin}/health/ready"
  } : {})
}

# shop-api refuses to start without these when the storefronts are public (SHOP_REQUIRE_STRIPE) or
# when payouts, Connect transfers or originals are on, and one failing component fails the whole App
# Platform deployment. The apply workflow refuses to run in those cases too.
locals {
  stripe_dependent_shop_features = concat(
    var.storefronts_public ? ["storefronts_public"] : [],
    [for name, value in {
      shop_payouts_enabled           = var.shop_payouts_enabled
      shop_connect_transfers_enabled = var.shop_connect_transfers_enabled
      shop_originals_enabled         = var.shop_originals_enabled
    } : name if value == "true"],
  )
}

check "shop_api_stripe_secrets" {
  assert {
    condition     = length(local.stripe_dependent_shop_features) == 0 || nonsensitive(trimspace(var.stripe_shop_secret_key) != "" && trimspace(var.stripe_shop_webhook_secret) != "")
    error_message = "${join(", ", local.stripe_dependent_shop_features)} need stripe_shop_secret_key and stripe_shop_webhook_secret: shop-api will not start and the deployment will fail."
  }
}

