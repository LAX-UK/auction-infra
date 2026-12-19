# Settings LAX Bid, the sign-in service and LAX Account need when production moves from the
# release branch to main. Everything here is additive: the release build ignores variables it does
# not read, so this can be applied before the maintenance window. Names the release build still
# reads (COOKIE_DOMAIN, OIDC_ISSUER, JWKS_URL, BREVO_*, MARKETING_CONTACT_SYNC_PROVIDER) stay in
# main.tf until the cutover is done.
#
# Every secret comes from a GitHub `prod` environment secret through TF_VAR_* (see the monorepo's
# terraform-plan-prod.yml and terraform-apply-prod.yml). Nothing is generated or stored here.
#
# Shop and lax.art are not part of this step: no Shop or lax.art component, secret or flag is
# added. Where Bid, auth or Account read a Shop or lax.art setting, it is left unset so the feature
# stays off (auth: SHOP_API_INTERNAL_BASE_URL, so self-service deletion fails closed; api:
# SHOP_API_INTERNAL_URL, so art-listing actions answer 503; web and Account: the Shop and lax.art
# link URLs, so those links are omitted).

locals {
  account_origin = "https://${local.domain.account}"

  # Machine client ids: any identifiers, but auth refuses two that are equal. These are the ids
  # test runs with. Only the secrets are sensitive; they come from GitHub prod secrets.
  identity_machine_client_id   = "auth-service"
  staff_email_change_client_id = "staff-email-change"
  data_requests_client_id      = "bid-data-requests"
  subject_export_worker_id     = "subject-export-worker"
  subject_export_reader_id     = "subject-export"

  # Public page cache purge (docs/runbooks/public-page-cache.md in the monorepo). Optional: with
  # neither setting, api and worker send no purge and the web route answers 404.
  web_revalidate_configured = var.web_revalidate_url != ""
  web_revalidate_sender_env = local.web_revalidate_configured ? [
    { key = "WEB_REVALIDATE_URL", value = var.web_revalidate_url, type = "GENERAL", scope = "RUN_TIME" },
    { key = "WEB_REVALIDATE_SECRET", value = var.web_revalidate_secret, type = "SECRET", scope = "RUN_TIME" },
  ] : []
  web_revalidate_receiver_env = local.web_revalidate_configured ? [
    { key = "WEB_REVALIDATE_SECRET", value = var.web_revalidate_secret, type = "SECRET", scope = "RUN_TIME" },
  ] : []

  cutover_env = {
    web = concat([
      # The Bid web server tells the API the visitor's address with this token (same value as api).
      { key = "API_SSR_CLIENT_IP_TOKEN", value = var.api_ssr_client_ip_token, type = "SECRET", scope = "RUN_TIME" },
      # Bid's sign-in client (BFF): apps/web/src/lib/bff/config.server.ts.
      { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
      { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
      { key = "NEXT_PUBLIC_SITE_URL", value = local.web_origin, type = "GENERAL", scope = "RUN_AND_BUILD_TIME" },
      { key = "OIDC_CLIENT_SECRET_LAX_BID_WEB", value = var.oidc_client_secret_lax_bid_web, type = "SECRET", scope = "RUN_TIME" },
      { key = "BID_BFF_SESSION_ENCRYPTION_KEY", value = var.bid_bff_session_encryption_key, type = "SECRET", scope = "RUN_TIME" },
      { key = "REDIS_URL", value = local.app_redis_uri, type = "SECRET", scope = "RUN_TIME" },
      # Per-visitor sign-in start limits (apps/web/src/lib/http/visitor-ip.ts).
      { key = "TRUSTED_PROXY_CIDRS", value = var.web_trusted_proxy_cidrs, type = "GENERAL", scope = "RUN_TIME" },
      { key = "TRUSTED_CLOUDFLARE_PROXY_CIDRS", value = local.cloudflare_proxy_cidrs, type = "GENERAL", scope = "RUN_TIME" },
      # Silent sign-in across LAX products, as on test (apps/web/src/lib/auth/silent-sign-in).
      { key = "SILENT_SSO_ENABLED", value = "true", type = "GENERAL", scope = "RUN_TIME" },
      # Rollout flags the live spec already carries; unset means off in production.
      { key = "STRICT_BID_ELIGIBILITY_ENABLED", value = var.strict_bid_eligibility_enabled, type = "GENERAL", scope = "RUN_TIME" },
      { key = "KYC_ONBOARDING_ENABLED", value = var.kyc_onboarding_enabled, type = "GENERAL", scope = "RUN_TIME" },
      { key = "FULL_BUYER_ONBOARDING_ENABLED", value = var.full_buyer_onboarding_enabled, type = "GENERAL", scope = "RUN_TIME" },
      { key = "MARKETING_PROMPTS_ENABLED", value = var.marketing_prompts_enabled, type = "GENERAL", scope = "RUN_TIME" },
    ], local.web_revalidate_receiver_env)

    api = concat([
      # Discovery and token calls go to auth's internal address; tokens still carry the public issuer.
      { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
      { key = "API_SSR_CLIENT_IP_TOKEN", value = var.api_ssr_client_ip_token, type = "SECRET", scope = "RUN_TIME" },
      { key = "API_TRUSTED_PROXY_CIDRS", value = var.api_trusted_proxy_cidrs, type = "GENERAL", scope = "RUN_TIME" },
      { key = "API_TRUSTED_CLOUDFLARE_PROXY_CIDRS", value = local.cloudflare_proxy_cidrs, type = "GENERAL", scope = "RUN_TIME" },
      # The API and the sign-in service authenticate each other with this pair (same on auth).
      { key = "IDENTITY_MACHINE_CLIENT_ID", value = local.identity_machine_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_MACHINE_CLIENT_SECRET", value = var.identity_machine_client_secret, type = "SECRET", scope = "RUN_TIME" },
      # Bid admin: staff-assisted email change and Data requests (Compliance), each with its own
      # credential for the sign-in service (auth checks the same pair).
      { key = "IDENTITY_STAFF_EMAIL_CHANGE_CLIENT_ID", value = local.staff_email_change_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_STAFF_EMAIL_CHANGE_CLIENT_SECRET", value = var.staff_email_change_machine_client_secret, type = "SECRET", scope = "RUN_TIME" },
      { key = "IDENTITY_DATA_REQUESTS_CLIENT_ID", value = local.data_requests_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_DATA_REQUESTS_CLIENT_SECRET", value = var.data_requests_machine_client_secret, type = "SECRET", scope = "RUN_TIME" },
      # "Download my data": the pair Bid checks when the worker collects a person's Bid records.
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_ID", value = local.subject_export_reader_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_SECRET", value = var.subject_export_reader_client_secret, type = "SECRET", scope = "RUN_TIME" },
      # Signs the confirm and stop links in alert emails (same on worker).
      { key = "ALERT_LINK_SECRET", value = var.alert_link_secret, type = "SECRET", scope = "RUN_TIME" },
      { key = "STRICT_BID_ELIGIBILITY_ENABLED", value = var.strict_bid_eligibility_enabled, type = "GENERAL", scope = "RUN_TIME" },
    ], local.web_revalidate_sender_env)

    auth = [
      # Auth sends its verification and reset emails through the API; the localhost default is
      # refused in production (apps/auth/src/env.ts).
      { key = "API_INTERNAL_BASE_URL", value = local.api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
      # Logout and security-event deliveries reach web, api and Account by internal address.
      { key = "IDENTITY_DELIVERY_ORIGIN_OVERRIDES", value = local.delivery_origin_overrides, type = "GENERAL", scope = "RUN_TIME" },
      { key = "LAX_ART_ORIGIN", value = "https://${local.domain.art}", type = "GENERAL", scope = "RUN_TIME" },
      { key = "LAX_ACCOUNT_ORIGIN", value = local.account_origin, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_MACHINE_CLIENT_ID", value = local.identity_machine_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_MACHINE_CLIENT_SECRET", value = var.identity_machine_client_secret, type = "SECRET", scope = "RUN_TIME" },
      { key = "STAFF_EMAIL_CHANGE_MACHINE_CLIENT_ID", value = local.staff_email_change_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "STAFF_EMAIL_CHANGE_MACHINE_CLIENT_SECRET", value = var.staff_email_change_machine_client_secret, type = "SECRET", scope = "RUN_TIME" },
      { key = "DATA_REQUESTS_MACHINE_CLIENT_ID", value = local.data_requests_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "DATA_REQUESTS_MACHINE_CLIENT_SECRET", value = var.data_requests_machine_client_secret, type = "SECRET", scope = "RUN_TIME" },
      # "Download my data": the worker's credential for the progress route, and read-only keys to
      # the private export bucket so auth can sign 5-minute downloads (subject_exports.tf).
      { key = "SUBJECT_EXPORT_MACHINE_CLIENT_ID", value = local.subject_export_worker_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_MACHINE_CLIENT_SECRET", value = var.subject_export_machine_client_secret, type = "SECRET", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_BUCKET", value = digitalocean_spaces_bucket.subject_exports.name, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_REGION", value = local.region, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_ENDPOINT", value = local.subject_export_endpoint, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_READ_ACCESS_KEY_ID", value = digitalocean_spaces_key.subject_export_read.access_key, type = "SECRET", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_READ_SECRET_ACCESS_KEY", value = digitalocean_spaces_key.subject_export_read.secret_key, type = "SECRET", scope = "RUN_TIME" },
    ]

    ws = [
      # The renamed issuer setting; ws refuses to start in production without it (apps/ws/src/env.ts).
      { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
      { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
    ]

    worker = concat([
      { key = "ALERT_LINK_SECRET", value = var.alert_link_secret, type = "SECRET", scope = "RUN_TIME" },
      # "Download my data" (docs/runbooks/subject-data-export.md). Copies cover LAX Account
      # (always) and Bid only: Shop's API is not in this stack, so no SHOP_API_INTERNAL_BASE_URL.
      # Bid's address is the worker's API_INTERNAL_BASE_URL (main.tf).
      { key = "SUBJECT_EXPORT_PRODUCTS", value = "bid", type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_MACHINE_CLIENT_ID", value = local.subject_export_worker_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_MACHINE_CLIENT_SECRET", value = var.subject_export_machine_client_secret, type = "SECRET", scope = "RUN_TIME" },
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_ID", value = local.subject_export_reader_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_SECRET", value = var.subject_export_reader_client_secret, type = "SECRET", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_BUCKET", value = digitalocean_spaces_bucket.subject_exports.name, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_REGION", value = local.region, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_ENDPOINT", value = local.subject_export_endpoint, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_WRITE_ACCESS_KEY_ID", value = digitalocean_spaces_key.subject_export_write.access_key, type = "SECRET", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_WRITE_SECRET_ACCESS_KEY", value = digitalocean_spaces_key.subject_export_write.secret_key, type = "SECRET", scope = "RUN_TIME" },
    ], local.web_revalidate_sender_env)

    # The ceiling is read only by main's migrate-prod.js. Left unset, main applies through its
    # default (0159); the window sets it to "head" (packages/db/src/production-migration-ceiling.ts).
    migrate = trimspace(var.production_migration_through) == "" ? [] : [
      { key = "PRODUCTION_MIGRATION_THROUGH", value = trimspace(var.production_migration_through), type = "GENERAL", scope = "RUN_TIME" },
    ]
  }

  account_image_tag = var.account_image_tag != "" ? var.account_image_tag : var.app_image_tag

  # Build-only Sentry settings stay out of Account's runtime env, as for auth (main.tf).
  account_sentry_env = [
    for item in local.sentry_env_for["account"] :
    item if !contains(["SENTRY_AUTH_TOKEN", "SENTRY_ORG"], item.key)
  ]

  # LAX Account (apps/account). It joins the app only when account_enabled is true, because the
  # lax-prod-account image is built by main's image build and does not exist before the cutover.
  account_components = var.account_enabled ? [
    {
      name            = "account"
      kind            = "service"
      source_dir      = "/"
      dockerfile_path = "apps/account/Dockerfile"
      image_tag       = local.account_image_tag
      http_port       = 3040
      # Owner decision (26 Nov): one professional-xs instance.
      instance_size  = "professional-xs"
      instance_count = 1
      # Readiness loads Account's whole config, so a misconfigured Account is not admitted. Delay
      # and period are test's for its account component.
      health_check_path                  = "/health/ready"
      health_check_initial_delay_seconds = 45
      health_check_period_seconds        = 10
      domain                             = local.domain.account
      primary_domain                     = false
      env = concat([
        { key = "NODE_ENV", value = "production", type = "GENERAL", scope = "RUN_TIME" },
        { key = "LAX_ACCOUNT_PUBLIC_ORIGIN", value = local.account_origin, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_ISSUER_URL", value = local.oidc_issuer_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_INTERNAL_BASE_URL", value = local.auth_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "OIDC_CLIENT_SECRET_LAX_ACCOUNT_WEB", value = var.oidc_client_secret_lax_account_web, type = "SECRET", scope = "RUN_TIME" },
        { key = "LAX_ACCOUNT_SESSION_ENCRYPTION_KEY", value = var.lax_account_session_encryption_key, type = "SECRET", scope = "RUN_TIME" },
        { key = "REDIS_URL", value = local.app_redis_uri, type = "SECRET", scope = "RUN_TIME" },
        { key = "LAX_BID_PUBLIC_URL", value = local.web_origin, type = "GENERAL", scope = "RUN_TIME" },
        # Read-only portfolio: Account reads the person's Bid activity from the API.
        { key = "LAX_BID_API_URL", value = local.api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
        { key = "TRUSTED_PROXY_CIDRS", value = var.account_trusted_proxy_cidrs, type = "GENERAL", scope = "RUN_TIME" },
        { key = "TRUSTED_CLOUDFLARE_PROXY_CIDRS", value = local.cloudflare_proxy_cidrs, type = "GENERAL", scope = "RUN_TIME" },
      ], local.account_sentry_env)
    },
  ] : []
}
