locals {
  environment = "test"
  region      = "lon1"
  # App Platform API returns the lon slug; lon1 here causes perpetual region drift and full redeploys.
  app_platform_region  = "lon"
  redis_region         = "lon1"
  branch               = "main"
  cookie_domain        = ".lax.bid"
  cors_allowed_origins = "https://test.lax.bid,https://test-api.lax.bid,https://test-auth.lax.bid,https://test-ws.lax.bid,https://test-shop.lax.bid,https://test-shop-admin.lax.bid,https://test-account.lax.bid,https://test-art.lax.bid"
  oidc_issuer_url      = "https://test-auth.lax.bid"
  api_public_url       = "https://test-api.lax.bid"
  web_origin           = "https://test.lax.bid"
  ws_public_url        = "wss://test-ws.lax.bid"
  # Server-to-server addresses inside the app: component name and its http_port. They never leave
  # App Platform, so they keep working while the public hosts are behind the maintenance page.
  api_internal_url  = "http://api:3001"
  auth_internal_url = "http://auth:3003"
  # Auth sends back-channel logout and security-event deliveries to the registered public origins;
  # each public origin is mapped to its component's internal address (public=internal pairs).
  delivery_origin_overrides = join(",", [
    "${local.web_origin}=http://web:3000",
    "${local.api_public_url}=${local.api_internal_url}",
    "https://${local.domain.account}=http://account:3040",
    "https://${local.domain.shop}=http://shop:3020",
    "https://${local.domain.shop_admin}=http://shop-admin:3030",
    "https://${local.domain.art}=http://art:3050",
  ])
  media_public_url = "https://lax-media.lon1.cdn.digitaloceanspaces.com"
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

  domain = {
    web        = "test.lax.bid"
    api        = "test-api.lax.bid"
    auth       = "test-auth.lax.bid"
    shop       = "test-shop.lax.bid"
    shop_admin = "test-shop-admin.lax.bid"
    art        = "test-art.lax.bid"
    account    = "test-account.lax.bid"
    ws         = "test-ws.lax.bid"
    media      = "test-media.lax.bid"
  }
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

# Stable internal cron secret (worker → API). Auto-generated when TF_VAR_cron_internal_secret is empty.
resource "random_password" "cron_internal_secret" {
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

resource "random_password" "identity_rate_limit_probe_secret" {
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

resource "random_id" "shop_admin_session_encryption_key" {
  byte_length = 32
}

resource "random_id" "account_session_encryption_key" {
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

resource "random_id" "shop_identity_token_encryption_key" {
  byte_length = 32
}

resource "random_id" "bid_bff_session_encryption_key" {
  byte_length = 32
}

locals {
  effective_better_auth_secret       = var.better_auth_secret != "" ? var.better_auth_secret : random_password.better_auth_secret.result
  effective_check_in_token_secret    = var.check_in_token_secret != "" ? var.check_in_token_secret : random_password.check_in_token_secret.result
  effective_spaces_access_key_id     = var.spaces_access_key_id != "" ? var.spaces_access_key_id : "pending-media-spaces-access-key"
  effective_spaces_secret_key        = var.spaces_secret_access_key != "" ? var.spaces_secret_access_key : "pending-media-spaces-secret-key"
  effective_shopify_webhook_secret   = var.shopify_webhook_secret != "" ? var.shopify_webhook_secret : "pending-shopify-webhook-secret"
  effective_wordpress_secret         = var.wordpress_webhook_secret != "" ? var.wordpress_webhook_secret : "pending-wordpress-webhook-secret"
  effective_email_unsubscribe_secret = var.email_unsubscribe_secret != "" ? var.email_unsubscribe_secret : random_password.email_unsubscribe_secret.result
  # Auto-generate a stable cron secret if one is not supplied via TF_VAR_cron_internal_secret.
  effective_cron_internal_secret = var.cron_internal_secret != "" ? var.cron_internal_secret : random_password.cron_internal_secret.result

  rolling_image_tag = var.app_image_tag != "" ? var.app_image_tag : local.environment
  # Monorepo components: a per-component pin wins, otherwise they share app_image_tag.
  web_image_tag           = var.web_image_tag != "" ? var.web_image_tag : var.app_image_tag
  api_image_tag           = var.api_image_tag != "" ? var.api_image_tag : var.app_image_tag
  ws_image_tag            = var.ws_image_tag != "" ? var.ws_image_tag : var.app_image_tag
  worker_image_tag        = var.worker_image_tag != "" ? var.worker_image_tag : var.app_image_tag
  migrate_image_tag       = var.migrate_image_tag != "" ? var.migrate_image_tag : var.app_image_tag
  auth_image_tag          = var.auth_image_tag != "" ? var.auth_image_tag : var.app_image_tag
  shop_identity_image_tag = var.shop_identity_image_tag != "" ? var.shop_identity_image_tag : local.rolling_image_tag
  shop_image_tag          = var.shop_image_tag != "" ? var.shop_image_tag : local.rolling_image_tag
  shop_api_image_tag      = var.shop_api_image_tag != "" ? var.shop_api_image_tag : local.rolling_image_tag
  shop_admin_image_tag    = var.shop_admin_image_tag != "" ? var.shop_admin_image_tag : local.rolling_image_tag
  art_image_tag           = var.art_image_tag != "" ? var.art_image_tag : local.rolling_image_tag
  account_image_tag       = var.account_image_tag != "" ? var.account_image_tag : local.rolling_image_tag

  common_secret_env = [
    { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
    # APP_ENV separates deployment environment from Node.js mode so test keys (sk_test_) are valid.
    { key = "APP_ENV", value = "test", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
    { key = "LOG_LEVEL", value = "debug", type = "GENERAL", scope = "RUN_TIME" },
    { key = "COOKIE_DOMAIN", value = local.cookie_domain, type = "GENERAL", scope = "RUN_TIME" },
    { key = "BETTER_AUTH_SECRET", value = local.effective_better_auth_secret, type = "SECRET", scope = "RUN_TIME" },
    { key = "GOOGLE_CLIENT_ID", value = var.google_client_id, type = "SECRET", scope = "RUN_TIME" },
    { key = "GOOGLE_CLIENT_SECRET", value = var.google_client_secret, type = "SECRET", scope = "RUN_TIME" },
    { key = "APPLE_CLIENT_ID", value = var.apple_client_id, type = "SECRET", scope = "RUN_TIME" },
    { key = "APPLE_CLIENT_SECRET", value = var.apple_client_secret, type = "SECRET", scope = "RUN_TIME" }
  ]

  # Compliance thresholds shared by api and worker. Both read the same KYC_* and SOF_* keys
  # (apps/api/src/env.ts, apps/worker/src/env.ts); one list keeps them from drifting apart.
  compliance_thresholds_env = [
    { key = "KYC_THRESHOLD_AMOUNT", value = var.kyc_threshold_amount, type = "GENERAL", scope = "RUN_TIME" },
    { key = "KYC_THRESHOLD_CURRENCY", value = var.kyc_threshold_currency, type = "GENERAL", scope = "RUN_TIME" },
    { key = "SOF_THRESHOLD_AMOUNT", value = var.sof_threshold_amount, type = "GENERAL", scope = "RUN_TIME" },
    { key = "SOF_THRESHOLD_CURRENCY", value = var.sof_threshold_currency, type = "GENERAL", scope = "RUN_TIME" },
    { key = "SOF_APPROVAL_VALIDITY_DAYS", value = var.sof_approval_validity_days, type = "GENERAL", scope = "RUN_TIME" },
  ]

  # Email env shared by api / auth / worker. POSTMARK_SERVER_TOKEN is enforced by the app-side
  # superRefine when EMAIL_PROVIDER=postmark; with provider=console it can be empty.
  email_common_env = [
    { key = "EMAIL_PROVIDER", value = var.email_provider, type = "GENERAL", scope = "RUN_TIME" },
    { key = "EMAIL_FROM", value = var.email_from, type = "GENERAL", scope = "RUN_TIME" },
    { key = "EMAIL_REPLY_TO", value = var.email_reply_to, type = "GENERAL", scope = "RUN_TIME" },
    { key = "POSTMARK_TRANSACTIONAL_STREAM", value = var.postmark_transactional_stream, type = "GENERAL", scope = "RUN_TIME" },
    { key = "POSTMARK_BROADCAST_STREAM", value = var.postmark_broadcast_stream, type = "GENERAL", scope = "RUN_TIME" },
    { key = "POSTMARK_SERVER_TOKEN", value = var.postmark_server_token, type = "SECRET", scope = "RUN_TIME" },
  ]

  # Twilio Verify — phone OTP for profile verification and phone sign-in (apps/api + apps/auth).
  phone_verification_common_env = [
    { key = "ENABLE_PHONE_VERIFICATION", value = var.enable_phone_verification, type = "GENERAL", scope = "RUN_TIME" },
    { key = "TWILIO_ACCOUNT_SID", value = var.twilio_account_sid, type = "SECRET", scope = "RUN_TIME" },
    { key = "TWILIO_VERIFY_SERVICE_SID", value = var.twilio_verify_service_sid, type = "SECRET", scope = "RUN_TIME" },
    { key = "TWILIO_API_KEY_SID", value = var.twilio_api_key_sid, type = "SECRET", scope = "RUN_TIME" },
    { key = "TWILIO_API_KEY_SECRET", value = var.twilio_api_key_secret, type = "SECRET", scope = "RUN_TIME" },
  ]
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
  source      = "../../modules/postgres-cluster"
  name        = "lax-${local.environment}-postgres"
  environment = local.environment
  region      = local.region
  # 2 GB allows ~47 connections; 1 GB (25, 22 usable) was exhausted by the test apps during deploys.
  size          = "db-s-1vcpu-2gb"
  node_count    = 1
  database_name = "auction"
}

module "redis" {
  source      = "../../modules/redis-cluster"
  name        = "lax-${local.environment}-redis"
  environment = local.environment
  region      = local.redis_region
  size        = "db-s-1vcpu-1gb"
  node_count  = 1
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

  # Zoho artwork sync: stays off unless the OAuth trio is configured. Reading signed notices
  # requires the worker to process inbound webhook events.
  zoho_artwork_sync_mode      = local.zoho_crm_oauth_configured ? var.zoho_artwork_sync_mode : "off"
  zoho_artwork_writeback_mode = local.zoho_crm_oauth_configured ? var.zoho_artwork_writeback_mode : "off"

  # The artwork stock location write (Products.LAX_Location) needs the same OAuth trio; without it
  # it stays off so the worker boots (apps/worker/src/env.ts requires the trio when not off).
  zoho_artwork_location_mode = local.zoho_crm_oauth_configured ? var.zoho_artwork_location_mode : "off"

  # LAX listing sync and QC-ready need the same OAuth trio; without it they stay off so the worker
  # boots (apps/worker/src/env.ts requires the trio whenever either mode is not off).
  zoho_artwork_listing_mode   = local.zoho_crm_oauth_configured ? var.zoho_artwork_listing_mode : "off"
  zoho_qc_ready_mode          = local.zoho_crm_oauth_configured ? var.zoho_qc_ready_mode : "off"
  zoho_fulfilment_mirror_mode = local.zoho_crm_oauth_configured ? var.zoho_fulfilment_mirror_mode : "off"
  # QC-ready reads Zoho notices, so the worker must process inbound webhook events for it too.
  worker_webhook_events_process = local.zoho_artwork_sync_mode != "off" || local.zoho_qc_ready_mode != "off"

  database_url_auth   = "postgresql://auth_app:${urlencode(random_password.auth_app.result)}@${module.postgres.host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  database_url_api    = "postgresql://api_app:${urlencode(random_password.api_app.result)}@${module.postgres.host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  database_url_shop   = "postgresql://shop_app:${urlencode(random_password.shop_app.result)}@${module.postgres.host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  database_url_worker = "postgresql://worker_app:${urlencode(random_password.worker_app.result)}@${module.postgres.host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"

  # Host choice for the app's own runtime connections, in one place. When var.app_private_network
  # is true the app (attached to the VPC) uses the clusters' private hostnames; otherwise the
  # public ones, exactly as before. The public locals above (database_url_*) and the stack outputs
  # stay public on purpose: CI jobs and the postgresql provider run outside the VPC.
  app_db_host             = var.app_private_network ? module.postgres.private_host : module.postgres.host
  app_database_url_auth   = "postgresql://auth_app:${urlencode(random_password.auth_app.result)}@${local.app_db_host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  app_database_url_api    = "postgresql://api_app:${urlencode(random_password.api_app.result)}@${local.app_db_host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  app_database_url_shop   = "postgresql://shop_app:${urlencode(random_password.shop_app.result)}@${local.app_db_host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  app_database_url_worker = "postgresql://worker_app:${urlencode(random_password.worker_app.result)}@${local.app_db_host}:${module.postgres.port}/${module.postgres.database_name}?sslmode=require"
  app_database_url_owner  = var.app_private_network ? module.postgres.owner_private_uri : module.postgres.owner_uri
  app_redis_uri           = var.app_private_network ? module.redis.private_uri : module.redis.uri
  app_vpc_id              = var.app_private_network ? module.postgres.private_network_uuid : null

  auth_sentry_env = [
    for item in local.sentry_env_for["auth"] :
    item if !contains(["SENTRY_AUTH_TOKEN", "SENTRY_ORG"], item.key)
  ]

  components = [
    {
      name            = "web"
      image_tag       = local.web_image_tag
      kind            = "service"
      source_dir      = "/"
      dockerfile_path = "apps/web/Dockerfile"
      # web is prebuilt in CI (build args from web-build/test.env) and pushed
      # to DOCR, so it inherits var.app_deploy_source like the other components.
      # The NEXT_PUBLIC_* env entries below now act as RUN_TIME values.
      http_port         = 3000
      instance_size     = "basic-xs"
      instance_count    = 1
      health_check_path = "/api/health"
      domain            = local.domain.web
      primary_domain    = true
      env = concat(local.common_secret_env, local.sentry_env_for["web"], [
        { key = "NEXT_PUBLIC_API_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_WEB_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        # Product bar and footer links: an unset product is omitted in production builds.
        { key = "LAX_SHOP_STOREFRONT_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "NEXT_PUBLIC_COOKIE_DOMAIN", value = local.cookie_domain, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_AUTH_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_SITE_URL", value = local.web_origin, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_BID_WEB", value = random_password.oidc_bid_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "BID_BFF_SESSION_ENCRYPTION_KEY", value = random_id.bid_bff_session_encryption_key.b64_url, type = "SECRET", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = local.app_redis_uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "NEXT_PUBLIC_WS_URL", value = local.ws_public_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_MEDIA_BASE_URL", value = local.media_public_url, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_ENGLISH_ONLY_AUCTIONS", value = "true", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "INTERNAL_API_URL", value = local.api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "NEXT_PUBLIC_TURNSTILE_SITE_KEY", value = var.turnstile_site_key, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "CSP_ENFORCE", value = var.csp_enforce, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_CSP_REPORT_URI", value = var.next_public_csp_report_uri, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "NEXT_PUBLIC_ALLOW_INDEXING", value = "false", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
        { key = "SILENT_SSO_ENABLED", value = "true", type = "GENERAL", scope = "RUN_TIME" },
      ], local.feature_env.web)
    },
    {
      name              = "api"
      image_tag         = local.api_image_tag
      kind              = "service"
      source_dir        = "/"
      dockerfile_path   = "apps/api/Dockerfile"
      http_port         = 3001
      instance_size     = "basic-xxs"
      instance_count    = 1
      health_check_path = "/health/live"
      domain            = local.domain.api
      primary_domain    = false
      env = concat(local.common_secret_env, local.email_common_env, local.compliance_thresholds_env, local.phone_verification_common_env, local.sentry_env_for["api"], [
        { key = "DATABASE_URL", value = local.app_database_url_api, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_API", value = local.app_database_url_api, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_AUTH", value = local.app_database_url_auth, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_POOL_MAX", value = "4", type = "GENERAL", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = local.app_redis_uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "API_PUBLIC_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "WEB_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ACCOUNT_PUBLIC_ORIGIN", value = "https://${local.domain.account}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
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
        # Client replies to enquiry emails (docs/integrations/postmark-inbound.md in the monorepo). Off until the flag is true.
        { key = "ENQUIRY_INBOUND_REPLIES_ENABLED", value = var.enquiry_inbound_replies_enabled ? "true" : "false", type = "GENERAL", scope = "RUN_TIME" },
        # Staff answers from Bid admin go out by email; the api refuses this on while inbound replies are off.
        { key = "ENQUIRY_STAFF_REPLIES_ENABLED", value = var.enquiry_inbound_replies_enabled && var.enquiry_staff_replies_enabled ? "true" : "false", type = "GENERAL", scope = "RUN_TIME" },
        { key = "ENQUIRY_REPLY_TO_ADDRESS", value = var.enquiry_reply_to_address, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ENQUIRY_REPLY_TOKEN_SECRET", value = var.enquiry_reply_token_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "POSTMARK_INBOUND_WEBHOOK_BASIC_AUTH", value = var.postmark_inbound_webhook_basic_auth, type = "SECRET", scope = "RUN_TIME" },
        { key = "BREVO_WEBHOOK_SECRET", value = var.brevo_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "EMAIL_UNSUBSCRIBE_SECRET", value = local.effective_email_unsubscribe_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "REQUIRE_EMAIL_VERIFICATION", value = var.require_email_verification, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ENABLE_WHATSAPP_CHANNEL", value = var.enable_whatsapp_channel, type = "GENERAL", scope = "RUN_TIME" },
        { key = "VAPID_PUBLIC_KEY", value = var.vapid_public_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VAPID_PRIVATE_KEY", value = var.vapid_private_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VAPID_SUBJECT", value = var.vapid_subject, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ENGLISH_ONLY_AUCTIONS", value = "true", type = "GENERAL", scope = "RUN_TIME" },
        { key = "STRIPE_SECRET_KEY", value = var.stripe_secret_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "STRIPE_PUBLISHABLE_KEY", value = var.stripe_publishable_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VERIFF_API_KEY", value = var.veriff_api_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VERIFF_SHARED_SECRET", value = var.veriff_shared_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "VERIFF_API_BASE_URL", value = var.veriff_api_base_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "STRIPE_CONNECT_WEBHOOK_SECRET", value = var.stripe_connect_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "STRIPE_TRANSFERS_WEBHOOK_SECRET", value = var.stripe_transfers_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "STRIPE_PAYMENTS_WEBHOOK_SECRET", value = var.stripe_payments_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "CRON_INTERNAL_SECRET", value = local.effective_cron_internal_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "CHECK_IN_TOKEN_SECRET", value = local.effective_check_in_token_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "INVITE_EMAIL_FROM", value = var.invite_email_from, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OPS_SUPPORT_EMAIL", value = var.ops_support_email, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OPS_ONCALL_EMAIL", value = var.ops_oncall_email, type = "GENERAL", scope = "RUN_TIME" },
        { key = "BID_ENQUIRY_NOTIFICATION_EMAIL", value = var.bid_enquiry_notification_email, type = "GENERAL", scope = "RUN_TIME" },
        { key = "COLLECTION_BOOKING_EMAIL", value = var.collection_booking_email, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_CLIENT_ID", value = var.xero_client_id, type = "SECRET", scope = "RUN_TIME" },
        { key = "XERO_CLIENT_SECRET", value = var.xero_client_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "XERO_TOKEN_DEK_KEY", value = var.xero_token_dek_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "XERO_REDIRECT_URI", value = var.xero_redirect_uri, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_WEBHOOK_KEY", value = var.xero_webhook_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "XERO_DEFAULT_REVENUE_ACCOUNT_CODE", value = var.xero_default_revenue_account_code, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_DEFAULT_TAX_TYPE", value = var.xero_default_tax_type, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_INVOICE_BLOCKING", value = var.xero_invoice_blocking, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_POST_CONNECT_WEB_REDIRECT", value = var.xero_post_connect_web_redirect, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_USE_LEGAL_ENTITY_CONTACT", value = var.xero_use_legal_entity_contact, type = "GENERAL", scope = "RUN_TIME" },
        { key = "XERO_PAYOUT_BILL_ACCOUNT_CODE", value = var.xero_payout_bill_account_code, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_SYNC_ENABLED", value = var.atg_sync_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_WHITE_LABEL_BASE_URL", value = var.atg_white_label_base_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "AUTH_DEK_KEY", value = var.auth_dek_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "TURNSTILE_SECRET_KEY", value = var.turnstile_secret_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "VERIFY_ORIGIN", value = var.verify_origin, type = "GENERAL", scope = "RUN_TIME" }
        ],
        trimspace(var.zoho_artwork_webhook_secret) != "" ? [
          { key = "ZOHO_ARTWORK_WEBHOOK_SECRET", value = var.zoho_artwork_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        ] : [],
        trimspace(var.zoho_books_org_config) != "" ? [
          { key = "ZOHO_BOOKS_ORG_CONFIG", value = var.zoho_books_org_config, type = "SECRET", scope = "RUN_TIME" },
        ] : [],
        trimspace(var.zoho_books_notice_secret) != "" ? [
          { key = "ZOHO_BOOKS_NOTICE_SECRET", value = var.zoho_books_notice_secret, type = "SECRET", scope = "RUN_TIME" },
        ] : [],
        trimspace(var.zoho_qc_webhook_secret) != "" ? [
          { key = "ZOHO_QC_WEBHOOK_SECRET", value = var.zoho_qc_webhook_secret, type = "SECRET", scope = "RUN_TIME" },
        ] : [],
        local.feature_env.api,
      )
    },
    {
      name                               = "auth"
      image_tag                          = local.auth_image_tag
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/auth/Dockerfile"
      deploy_source                      = "image"
      http_port                          = 3003
      instance_size                      = "basic-xxs"
      instance_count                     = 1
      health_check_path                  = "/health/ready"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 15
      domain                             = local.domain.auth
      primary_domain                     = false
      env = concat(local.common_secret_env, local.email_common_env, local.phone_verification_common_env, local.auth_sentry_env, [
        { key = "DATABASE_URL", value = local.app_database_url_auth, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_AUTH", value = local.app_database_url_auth, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        # Required: apps/auth uses Redis to push BullMQ jobs from the Better Auth send-verification /
        # send-reset-password / databaseHooks.user.create.after hooks via IEmailService.enqueue().
        { key = "DATABASE_POOL_MAX", value = "3", type = "GENERAL", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = local.app_redis_uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "API_INTERNAL_BASE_URL", value = local.api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        # Account deletion asks LAX Shop for blockers (open orders, unpaid payouts) before it proceeds.
        { key = "SHOP_API_INTERNAL_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        # Products account deletion asks before it starts or completes; required in production mode.
        { key = "IDENTITY_DELETION_ELIGIBILITY_PRODUCTS", value = "bid,shop", type = "GENERAL", scope = "RUN_TIME" },
        { key = "API_PUBLIC_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "IDENTITY_DELIVERY_ORIGIN_OVERRIDES", value = local.delivery_origin_overrides, type = "GENERAL", scope = "RUN_TIME" },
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
        # White-label auction sign-in; inert until ATG_SSO_ENABLED=true.
        { key = "ATG_SSO_ENABLED", value = var.atg_sso_enabled, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_SSO_SHARED_SECRET", value = var.atg_sso_shared_secret, type = "SECRET", scope = "RUN_TIME" },
        { key = "ATG_SSO_SECRET_ENCODING", value = var.atg_sso_secret_encoding, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_SSO_ISSUER", value = var.atg_sso_issuer, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_SSO_TENANT_ID", value = var.atg_sso_tenant_id, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_SSO_IDENTITY_URL", value = var.atg_sso_identity_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "ATG_SSO_RETURN_HOSTS", value = var.atg_sso_return_hosts, type = "GENERAL", scope = "RUN_TIME" },
        { key = "TURNSTILE_SITE_KEY", value = var.turnstile_site_key, type = "GENERAL", scope = "RUN_TIME" },
        { key = "TURNSTILE_SECRET_KEY", value = var.turnstile_secret_key, type = "SECRET", scope = "RUN_TIME" }
      ], local.feature_env.auth)
    },
    {
      name                               = "shop-identity"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/shop-identity/Dockerfile"
      image_repository                   = "lax-test-shop-identity"
      image_tag                          = local.shop_identity_image_tag
      deploy_source                      = "image"
      http_port                          = 3010
      instance_size                      = "basic-xxs"
      instance_count                     = 1
      health_check_path                  = "/health/ready"
      health_check_initial_delay_seconds = 30
      health_check_period_seconds        = 10
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "DATABASE_URL", value = local.app_database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_SHOP", value = local.app_database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_POOL_MAX", value = "2", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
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
      image_repository                   = "lax-test-shop-identity"
      image_tag                          = local.shop_identity_image_tag
      deploy_source                      = "image"
      http_port                          = 3010
      instance_size                      = "basic-xxs"
      instance_count                     = 1
      health_check_path                  = "/health/ready"
      health_check_initial_delay_seconds = 30
      health_check_period_seconds        = 10
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "DATABASE_URL", value = local.app_database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_SHOP", value = local.app_database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_POOL_MAX", value = "2", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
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
      image_repository                   = "lax-test-shop-api"
      image_tag                          = local.shop_api_image_tag
      deploy_source                      = "image"
      instance_size                      = "basic-xs"
      instance_count                     = 1
      http_port                          = 3011
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 30
      health_check_period_seconds        = 10
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "APP_ENV", value = "test", type = "GENERAL", scope = "RUN_TIME" },
        { key = "PORT", value = "3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "DATABASE_URL_SHOP", value = local.app_database_url_shop, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_POOL_MAX", value = "4", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_PUBLIC_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_STOREFRONT_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ACCOUNT_PUBLIC_ORIGIN", value = "https://${local.domain.account}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_API_BFF_TOKEN", value = random_password.shop_api_bff_token.result, type = "SECRET", scope = "RUN_TIME" },
        # Verifies the identity service's machine token on the internal deletion-eligibility route.
        { key = "IDENTITY_MACHINE_CLIENT_ID", value = "auth-service", type = "GENERAL", scope = "RUN_TIME" },
        { key = "IDENTITY_MACHINE_CLIENT_SECRET", value = random_password.identity_machine_secret.result, type = "SECRET", scope = "RUN_TIME" },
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
        { key = "SHOP_ENQUIRY_NOTIFICATION_EMAIL", value = var.shop_enquiry_notification_email, type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_OPS_FINANCE_CLI_ENABLED", value = "true", type = "GENERAL", scope = "RUN_TIME" },
        # TEST placeholders — not production policy values.
        { key = "SHOP_VAT_STANDARD_RATE_BP", value = "2000", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_CANCELLATION_DAYS_AFTER_POSSESSION", value = "0", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_PERSONALISED_GOODS_CANCELLATION_EXEMPT", value = "false", type = "GENERAL", scope = "RUN_TIME" },
      ], local.feature_env.shop_api, local.sentry_env_for["shop-api"])
    },
    {
      name                               = "shop-admin"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/shop-admin/Dockerfile"
      image_repository                   = "lax-test-shop-admin"
      image_tag                          = local.shop_admin_image_tag
      deploy_source                      = "image"
      http_port                          = 3030
      instance_size                      = "basic-xxs"
      instance_count                     = 1
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 10
      domain                             = local.domain.shop_admin
      primary_domain                     = true
      env = concat([
        # The staff product switcher asks Bid which tools the signed-in person may open.
        { key = "BID_API_INTERNAL_BASE_URL", value = local.api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_ID", value = "lax-shop-admin", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_SHOP_ADMIN", value = random_password.oidc_shop_admin_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_API_BASE_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = local.app_redis_uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_ADMIN_PUBLIC_ORIGIN", value = "https://${local.domain.shop_admin}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "SHOP_ADMIN_SESSION_ENCRYPTION_KEY", value = random_id.shop_admin_session_encryption_key.b64_url, type = "SECRET", scope = "RUN_TIME" },
        { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_SHOP_STOREFRONT_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ADMIN_CRM_RECORD_URL_TEMPLATE", value = var.lax_admin_crm_record_url_template, type = "GENERAL", scope = "RUN_TIME" },
      ], local.sentry_env_for["shop-admin"])
    },
    {
      name                               = "account"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/account/Dockerfile"
      image_repository                   = "lax-test-account"
      image_tag                          = local.account_image_tag
      deploy_source                      = "image"
      http_port                          = 3040
      instance_size                      = "basic-xxs"
      instance_count                     = 1
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 10
      domain                             = local.domain.account
      primary_domain                     = true
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_ID", value = "lax-account-web", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_ACCOUNT_WEB", value = random_password.oidc_account_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "LAX_ACCOUNT_PUBLIC_ORIGIN", value = "https://${local.domain.account}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_BID_PUBLIC_URL", value = "https://${local.domain.web}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_SHOP_PUBLIC_URL", value = "https://${local.domain.shop}", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
        # Read-only portfolio: Account exchanges for lax.portfolio.read tokens and reads each product.
        { key = "LAX_BID_API_URL", value = local.api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_SHOP_API_URL", value = "http://shop-api:3011", type = "GENERAL", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = local.app_redis_uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "LAX_ACCOUNT_SESSION_ENCRYPTION_KEY", value = random_id.account_session_encryption_key.b64_url, type = "SECRET", scope = "RUN_TIME" },
      ], local.sentry_env_for["account"])
    },
    {
      name                               = "shop"
      kind                               = "service"
      source_dir                         = "/"
      dockerfile_path                    = "apps/shop/Dockerfile"
      image_repository                   = "lax-test-shop"
      image_tag                          = local.shop_image_tag
      deploy_source                      = "image"
      http_port                          = 3020
      instance_size                      = "basic-xs"
      instance_count                     = 1
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 10
      domain                             = local.domain.shop
      primary_domain                     = true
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
      image_repository                   = "lax-test-art"
      image_tag                          = local.art_image_tag
      deploy_source                      = "image"
      http_port                          = 3050
      instance_size                      = "basic-xs"
      instance_count                     = 1
      health_check_path                  = "/health/live"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 10
      domain                             = local.domain.art
      primary_domain                     = true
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
      name              = "ws"
      image_tag         = local.ws_image_tag
      kind              = "service"
      source_dir        = "/"
      dockerfile_path   = "apps/ws/Dockerfile"
      http_port         = 3002
      instance_size     = "basic-xxs"
      instance_count    = 1
      health_check_path = "/health/live"
      domain            = local.domain.ws
      primary_domain    = false
      env = concat(
        [
          { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
          { key = "APP_ENV", value = "test", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
          { key = "REDIS_URL", value = local.app_redis_uri, type = "SECRET", scope = "RUN_TIME" },
          { key = "API_URL", value = local.api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
          # ws reads OIDC_ISSUER_URL and refuses to start in production without it.
          { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
          { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
          { key = "JWKS_URL", value = "${local.auth_internal_url}/.well-known/jwks.json", type = "GENERAL", scope = "RUN_TIME" },
          { key = "CORS_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_TIME" },
          { key = "LEGACY_WS_COOKIE_RELAY", value = "false", type = "GENERAL", scope = "RUN_TIME" },
        ],
        local.sentry_env_for["ws"],
      )
    },
    {
      name            = "worker"
      image_tag       = local.worker_image_tag
      kind            = "worker"
      source_dir      = "/"
      dockerfile_path = "apps/worker/Dockerfile"
      instance_size   = "basic-xxs"
      instance_count  = 1
      env = concat(
        local.email_common_env,
        local.compliance_thresholds_env,
        local.sentry_env_for["worker"],
        local.zoho_crm_oauth_configured ? [
          { key = "ZOHO_CRM_EXPECTED_ORG_TYPE", value = "sandbox", type = "GENERAL", scope = "RUN_TIME" },
        ] : [],
        trimspace(var.zoho_books_org_config) != "" ? [
          { key = "ZOHO_BOOKS_ORG_CONFIG", value = var.zoho_books_org_config, type = "SECRET", scope = "RUN_TIME" },
        ] : [],
        [
          { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
          { key = "APP_ENV", value = "test", type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
          { key = "DATABASE_URL", value = local.app_database_url_worker, type = "SECRET", scope = "RUN_TIME" },
          { key = "DATABASE_URL_WORKER", value = local.app_database_url_worker, type = "SECRET", scope = "RUN_TIME" },
          { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
          { key = "DATABASE_POOL_MAX", value = "3", type = "GENERAL", scope = "RUN_TIME" },
          { key = "REDIS_URL", value = local.app_redis_uri, type = "SECRET", scope = "RUN_TIME" },
          { key = "LOG_LEVEL", value = "debug", type = "GENERAL", scope = "RUN_TIME" },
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
          { key = "ZOHO_CRM_API_HOST", value = "https://sandbox.zohoapis.eu", type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_SYNC_MODE", value = local.zoho_crm_sync_mode, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_ENABLED_EVENT_TYPES", value = local.zoho_crm_enabled_event_types, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_AUCTION_PIPELINE", value = var.zoho_crm_auction_pipeline, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_DEAL_STAGE_LOT_WON", value = var.zoho_crm_deal_stage_lot_won, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_DEAL_STAGE_PAYMENT_CAPTURED", value = var.zoho_crm_deal_stage_payment_captured, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_DEAL_STAGE_PAYMENT_REFUNDED", value = var.zoho_crm_deal_stage_payment_refunded, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_DEAL_STAGE_SHOP_PAID", value = var.zoho_crm_deal_stage_shop_paid, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_LEAD_CONVERSION_ENABLED", value = var.zoho_crm_lead_conversion_enabled, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_LEAD_STATUS_NEW", value = var.zoho_crm_lead_status_new, type = "GENERAL", scope = "RUN_TIME" },
          { key = "LAX_ACCOUNT_PUBLIC_ORIGIN", value = "https://${local.domain.account}", type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_CRM_UPSERT_TRIGGER", value = "[]", type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_ARTWORK_SYNC_MODE", value = local.zoho_artwork_sync_mode, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_ARTWORK_WRITEBACK_MODE", value = local.zoho_artwork_writeback_mode, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_ARTWORK_LOCATION_MODE", value = local.zoho_artwork_location_mode, type = "GENERAL", scope = "RUN_TIME" },
          { key = "WEBHOOK_EVENTS_PROCESS", value = local.worker_webhook_events_process ? "true" : "false", type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_ARTWORK_LISTING_MODE", value = local.zoho_artwork_listing_mode, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_QC_READY_MODE", value = local.zoho_qc_ready_mode, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ZOHO_FULFILMENT_MIRROR_MODE", value = local.zoho_fulfilment_mirror_mode, type = "GENERAL", scope = "RUN_TIME" },
          # The Zoho Product links back to lax.art and LAX Admin (CO-3F3, ZO-LL-ENV).
          { key = "LAX_ART_PUBLIC_URL", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
          { key = "LAX_ADMIN_PUBLIC_URL", value = "https://${local.domain.shop_admin}", type = "GENERAL", scope = "RUN_TIME" },
          # Test-mode Stripe and Veriff keys: the same variables the api uses (TJ-1).
          { key = "STRIPE_SECRET_KEY", value = var.stripe_secret_key, type = "SECRET", scope = "RUN_TIME" },
          { key = "VERIFF_API_KEY", value = var.veriff_api_key, type = "SECRET", scope = "RUN_TIME" },
          { key = "VERIFF_SHARED_SECRET", value = var.veriff_shared_secret, type = "SECRET", scope = "RUN_TIME" },
          # Collection calendar invites are sent by LAX Bid (TJ-5, TJ-8).
          { key = "COLLECTION_ORGANIZER_EMAIL", value = var.collection_organizer_email, type = "GENERAL", scope = "RUN_TIME" },
          { key = "COLLECTION_ORGANIZER_NAME", value = var.collection_organizer_name, type = "GENERAL", scope = "RUN_TIME" },
          { key = "MARKETING_CONTACT_SYNC_PROVIDER", value = "none", type = "GENERAL", scope = "RUN_TIME" },
          { key = "CRON_INTERNAL_SECRET", value = local.effective_cron_internal_secret, type = "SECRET", scope = "RUN_TIME" },
          { key = "ADMIN_EMAIL_ADDRESS", value = var.admin_email_address, type = "GENERAL", scope = "RUN_TIME" },
          { key = "API_INTERNAL_BASE_URL", value = local.api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
          { key = "API_PUBLIC_URL", value = local.api_public_url, type = "GENERAL", scope = "RUN_TIME" },
          { key = "WEB_ORIGIN", value = local.web_origin, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ATG_SYNC_ENABLED", value = var.atg_sync_enabled, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ATG_API_BASE_URL", value = var.atg_api_base_url, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ATG_API_USERNAME", value = var.atg_api_username, type = "SECRET", scope = "RUN_TIME" },
          { key = "ATG_API_PASSWORD", value = var.atg_api_password, type = "SECRET", scope = "RUN_TIME" },
          { key = "ATG_CLIENT_ID", value = var.atg_client_id, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ATG_PLATFORM_CODE", value = var.atg_platform_code, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ATG_INCREMENT_SET_ID", value = var.atg_increment_set_id, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ATG_DEFAULT_CATEGORY", value = var.atg_default_category, type = "GENERAL", scope = "RUN_TIME" },
          { key = "ATG_ARTIST_PLACEMENT", value = var.atg_artist_placement, type = "GENERAL", scope = "RUN_TIME" },
        ],
        local.feature_env.worker,
      )
    },
    {
      name            = "migrate"
      image_tag       = local.migrate_image_tag
      kind            = "job"
      source_dir      = "/"
      dockerfile_path = "docker/migrate.Dockerfile"
      # Test applies the full journal (including Shop commerce) via migrate.js; production uses migrate-prod.js ceilings.
      run_command    = "sh -ceu 'node packages/db/dist/migrate.js && node packages/db/dist/migrate-roles.js && node packages/db/dist/scripts/configure-oidc-clients.js'"
      instance_size  = "basic-xxs"
      instance_count = 1
      env = [
        { key = "DATABASE_URL", value = local.app_database_url_owner, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_URL_OWNER", value = local.app_database_url_owner, type = "SECRET", scope = "RUN_TIME" },
        { key = "DATABASE_CA_CERT", value = module.postgres.ca_certificate, type = "SECRET", scope = "RUN_TIME" },
        { key = "AUTH_APP_DB_PASSWORD", value = random_password.auth_app.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "API_APP_DB_PASSWORD", value = random_password.api_app.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "SHOP_APP_DB_PASSWORD", value = random_password.shop_app.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "WORKER_APP_DB_PASSWORD", value = random_password.worker_app.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "APP_ENV", value = "test", type = "GENERAL", scope = "RUN_TIME" },
        { key = "ONLINE_INDEX_STEP", value = "1", type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_BID_WEB", value = random_password.oidc_bid_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_SHOP_WEB", value = random_password.oidc_shop_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_SHOP_ADMIN", value = random_password.oidc_shop_admin_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_ACCOUNT_WEB", value = random_password.oidc_account_web_secret.result, type = "SECRET", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_ART_WEB", value = random_password.oidc_art_web_secret.result, type = "SECRET", scope = "RUN_TIME" }
      ]
    }
  ]
}

module "app" {
  source               = "../../modules/digitalocean-app"
  name                 = "lax-${local.environment}-app"
  environment          = local.environment
  region               = local.app_platform_region
  repository_clone_url = var.repository_clone_url
  branch               = local.branch
  deploy_source        = var.app_deploy_source
  image_tag            = var.app_image_tag
  docr_registry_name   = var.docr_registry_name
  components           = local.components
  vpc_id               = local.app_vpc_id
  path_routes = concat([
    {
      authority   = local.domain.web
      path_prefix = "/q"
      component   = "api"
    },
    {
      authority   = local.domain.shop
      path_prefix = "/webhooks"
      component   = "shop-api"
    },
  ], module.shop_identity_routes.path_routes, module.art_identity_routes.path_routes)
  depends_on = [module.postgres_rbac]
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
  uptime_targets = {
    web        = "https://${local.domain.web}/api/health"
    api        = "https://${local.domain.api}/health/live"
    auth       = "https://${local.domain.auth}/health/live"
    shop       = "https://${local.domain.shop}/health/ready"
    art        = "https://${local.domain.art}/health/live"
    shop_admin = "https://${local.domain.shop_admin}/health/ready"
    account    = "https://${local.domain.account}/health/live"
    ws         = "https://${local.domain.ws}/health/live"
  }
}
