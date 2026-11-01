variable "ops_alert_email" {
  type        = string
  default     = ""
  description = "Verified team email in DigitalOcean for DB monitor + uptime alert notifications. Empty skips those alert resources."
}

variable "digitalocean_project_id" {
  type        = string
  default     = ""
  description = "Override DO project UUID. If empty: use persistent-prod remote output, else lookup by API name lax-prod-project."
}

variable "digitalocean_token" {
  type      = string
  sensitive = true
}
variable "cloudflare_api_token" {
  type      = string
  sensitive = true
}
variable "cloudflare_account_id" {
  type      = string
  sensitive = true
}
variable "sentry_auth_token" {
  type      = string
  default   = ""
  sensitive = true
}
variable "sentry_organization_slug" {
  type    = string
  default = "lax-bid"
}
variable "sentry_team_slug" {
  type    = string
  default = "lax-engineering"
}

variable "repository_clone_url" {
  type    = string
  default = "https://github.com/LAX-UK/monorepo.git"
}

# DigitalOcean returns "Git branch not found" if this branch does not exist on the repo.
# Default release matches .github/workflows/app-deploy-prod.yml; override via TF_VAR_app_git_branch.
variable "app_git_branch" {
  type        = string
  default     = "release"
  description = "Git branch App Platform builds from (must exist on GitHub)."
}

# Prebuilt-image deploys (see docker/migrate.Dockerfile + .github/workflows/build-images.yml).
# Default "github" keeps the current build-on-DO behavior so applying this change is inert.
# Set to "image" (TF_VAR_app_deploy_source=image) ONLY after the DOCR registry exists and CI
# has pushed every component image at least once, otherwise app create/update fails on a
# missing image. See terraform/BOOTSTRAP.md.
variable "app_deploy_source" {
  type        = string
  default     = "github"
  description = "github = App Platform builds from the repo (default); image = pull prebuilt images from DOCR."
}

variable "docr_registry_name" {
  type        = string
  default     = "lax-bid"
  description = "Account DOCR registry name. Must match persistent prod output and CI DOCR_REGISTRY."
}

variable "app_image_tag" {
  type        = string
  default     = ""
  description = "DOCR tag the app pins to when app_deploy_source = image. Empty falls back to the environment name."

  validation {
    condition = (
      var.app_deploy_source != "image" ||
      can(regex("^[0-9a-f]{40}$", var.app_image_tag))
    )
    error_message = "When app_deploy_source is \"image\", app_image_tag must be a 40-character lowercase git SHA."
  }
}
variable "better_auth_secret" {
  type      = string
  default   = ""
  sensitive = true
}
variable "google_client_id" {
  type      = string
  default   = ""
  sensitive = true
}
variable "google_client_secret" {
  type      = string
  default   = ""
  sensitive = true
}
variable "apple_client_id" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Apple Services ID used for Sign in with Apple."
}
variable "apple_client_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Generated Apple client-secret JWT. Rotate at least every 180 days."
}
variable "apple_domain_association" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Apple domain association file content served by apps/auth for Sign in with Apple verification."
}
variable "spaces_access_key_id" {
  type      = string
  default   = ""
  sensitive = true
}
variable "spaces_secret_access_key" {
  type      = string
  default   = ""
  sensitive = true
}
variable "shopify_webhook_secret" {
  type      = string
  default   = ""
  sensitive = true
}
variable "wordpress_webhook_secret" {
  type      = string
  default   = ""
  sensitive = true
}
variable "zoho_client_id" {
  type      = string
  default   = ""
  sensitive = true
}
variable "zoho_client_secret" {
  type      = string
  default   = ""
  sensitive = true
}
variable "zoho_refresh_token" {
  type      = string
  default   = ""
  sensitive = true
}

# --- Email pipeline (Postmark transactional + Zoho Campaigns newsletter push) ---
# Prod defaults: email_provider="postmark" and require_email_verification="true". Both apps/api and
# apps/auth will refuse to start when email_provider="postmark" without postmark_server_token, so
# that secret MUST be wired through TF_VAR_postmark_server_token before applying.
variable "email_provider" {
  type        = string
  default     = "postmark"
  description = "Email service provider. \"console\" stubs sends; \"postmark\" hits the live API."
  validation {
    condition     = contains(["console", "postmark"], var.email_provider)
    error_message = "email_provider must be \"console\" or \"postmark\"."
  }
}
variable "email_from" {
  type        = string
  default     = "LAX.BID by London Art Xchange <no-reply@mail.lax.bid>"
  description = "Default From header for transactional/notification mail."
}
variable "email_reply_to" {
  type        = string
  default     = "settlements@lax.bid"
  description = "Default Reply-To header (empty string disables Reply-To)."
}
variable "postmark_server_token" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Postmark Server token used by apps/worker to send mail. Required at runtime when email_provider=\"postmark\"."
}
variable "postmark_transactional_stream" {
  type        = string
  default     = "outbound"
  description = "Postmark message stream id used for per-user transactional/notification mail."
}
variable "postmark_broadcast_stream" {
  type        = string
  default     = "broadcast"
  description = "Postmark message stream id used for bulk/broadcast mail."
}
variable "postmark_webhook_basic_auth" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Basic Auth credential (user:password) Postmark uses to call /webhooks/postmark on apps/api."
}
variable "email_unsubscribe_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "HMAC secret for List-Unsubscribe tokens. Empty -> Terraform generates and persists a stable random secret. Rotation invalidates already-delivered unsubscribe links."
}
variable "require_email_verification" {
  type        = string
  default     = "true"
  description = "When \"true\", sign-in is gated on a verified email. Set to \"false\" temporarily during a Postmark outage."
  validation {
    condition     = contains(["true", "false"], var.require_email_verification)
    error_message = "require_email_verification must be the string \"true\" or \"false\"."
  }
}
variable "enable_whatsapp_channel" {
  type        = string
  default     = "false"
  description = "Feature flag for the WhatsApp notification channel (currently a stub)."
  validation {
    condition     = contains(["true", "false"], var.enable_whatsapp_channel)
    error_message = "enable_whatsapp_channel must be the string \"true\" or \"false\"."
  }
}

variable "org_module_hidden" {
  type        = bool
  default     = true
  description = "When true, hides the organisation module on production web and API (NEXT_PUBLIC_FORCE_ORG_MODULE / FORCE_ORG_MODULE kill switches). Set false to launch."
}

variable "zoho_campaigns_api_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Zoho Campaigns API key used by apps/worker for one-way newsletter push."
}
variable "zoho_campaigns_list_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Zoho Campaigns target list key used by apps/worker."
}

variable "brevo_api_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Brevo API v3 key for apps/worker marketing-contact sync (production only)."
}
variable "brevo_list_id" {
  type        = string
  default     = ""
  description = "Brevo contacts list id (numeric string) for marketing-contact sync."
}
variable "brevo_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Shared secret for POST /webhooks/brevo on apps/api (opt-out / bounce ingest)."
}

# --- Stripe + internal jobs + KYC + ops (apps/api, apps/worker) ---
variable "stripe_secret_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe secret key (sk_live_… in production)."
}
variable "stripe_publishable_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe publishable key (pk_live_… in production)."
}
variable "veriff_api_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Veriff API key (X-AUTH-CLIENT)."
}
variable "veriff_shared_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Veriff shared secret for webhook HMAC verification."
}
variable "veriff_api_base_url" {
  type        = string
  default     = "https://stationapi.veriff.com"
  description = "Veriff API base URL."
}

# --- Phone verification (Twilio Verify) ---
variable "enable_phone_verification" {
  type        = string
  default     = "true"
  description = "When \"true\", Twilio Verify credentials are required at runtime on apps/api and apps/auth."
  validation {
    condition     = contains(["true", "false"], var.enable_phone_verification)
    error_message = "enable_phone_verification must be the string \"true\" or \"false\"."
  }
}
variable "twilio_account_sid" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Twilio Account SID (AC…). Required when enable_phone_verification=true."
}
variable "twilio_verify_service_sid" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Twilio Verify Service SID (VA…)."
}
variable "twilio_api_key_sid" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Twilio API Key SID (SK…). Preferred over auth token in production."
}
variable "twilio_api_key_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Twilio API Key secret. Pair with twilio_api_key_sid."
}

variable "stripe_connect_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe Connect webhook signing secret (whsec_…)."
}
variable "stripe_transfers_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe Transfers webhook signing secret (whsec_…) for platform transfer events."
}
variable "stripe_payments_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe Payments webhook signing secret (whsec_…) for disputes/refunds."
}

# --- Shop V1 feature flags (apps/shop-api) ---
variable "shop_portal_ownership_enabled" {
  type        = string
  default     = "false"
  description = "SHOP_PORTAL_OWNERSHIP_ENABLED — owner portal /v1/me/* routes."
  validation {
    condition     = contains(["true", "false"], var.shop_portal_ownership_enabled)
    error_message = "shop_portal_ownership_enabled must be \"true\" or \"false\"."
  }
}
variable "shop_admin_enabled" {
  type        = string
  default     = "false"
  description = "SHOP_ADMIN_ENABLED — admin API routes."
  validation {
    condition     = contains(["true", "false"], var.shop_admin_enabled)
    error_message = "shop_admin_enabled must be \"true\" or \"false\"."
  }
}
variable "shop_payouts_enabled" {
  type        = string
  default     = "false"
  description = "SHOP_PAYOUTS_ENABLED."
  validation {
    condition     = contains(["true", "false"], var.shop_payouts_enabled)
    error_message = "shop_payouts_enabled must be \"true\" or \"false\"."
  }
}
variable "shop_third_party_enabled" {
  type        = string
  default     = "false"
  description = "SHOP_THIRD_PARTY_ENABLED."
  validation {
    condition     = contains(["true", "false"], var.shop_third_party_enabled)
    error_message = "shop_third_party_enabled must be \"true\" or \"false\"."
  }
}
variable "shop_originals_enabled" {
  type        = string
  default     = "false"
  description = "SHOP_ORIGINALS_ENABLED."
  validation {
    condition     = contains(["true", "false"], var.shop_originals_enabled)
    error_message = "shop_originals_enabled must be \"true\" or \"false\"."
  }
}
variable "shop_merchandise_enabled" {
  type        = string
  default     = "false"
  description = "SHOP_MERCHANDISE_ENABLED."
  validation {
    condition     = contains(["true", "false"], var.shop_merchandise_enabled)
    error_message = "shop_merchandise_enabled must be \"true\" or \"false\"."
  }
}
variable "shop_ops_alert_email" {
  type        = string
  default     = ""
  sensitive   = true
  description = "SHOP_OPS_ALERT_EMAIL — checkout ops alerts (falls back to enquiry email in app when unset)."
}

variable "cron_internal_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Shared secret for worker → API internal cron (min 32 chars in production)."
}
variable "kyc_threshold_amount" {
  type        = string
  default     = "1000"
  description = "KYC threshold in major currency units (string for App Platform env)."
}
variable "kyc_threshold_currency" {
  type        = string
  default     = "GBP"
  description = "ISO 4217 currency code for KYC threshold."
}

# --- Web Push (apps/api only; generate: npx web-push generate-vapid-keys) ---
variable "vapid_public_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "VAPID public key for browser push (exposed to clients via /users/me/push/vapid-key)."
}
variable "vapid_private_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "VAPID private key for signing push payloads. API only — never set on web."
}
variable "vapid_subject" {
  type        = string
  default     = "mailto:admin@lax.bid"
  description = "VAPID subject (mailto: or https: contact URI). Required with both keys for push to activate."
}

# --- Onsite event pass / check-in (apps/api) ---
variable "check_in_token_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "AES key for encrypted onsite-event pass tokens (admin resend). Empty -> Terraform generates and persists a stable random secret in state."
}
variable "invite_email_from" {
  type        = string
  default     = "LAX Events <no-reply@mail.lax.bid>"
  description = "From header for synchronous API mail via Postmark (onsite passes, membership invites). INVITE_EMAIL_FROM; falls back to EMAIL_FROM in app code when unset."
}

variable "ops_support_email" {
  type        = string
  default     = ""
  description = "Support inbox for ops alerts (e.g. support@lax.bid)."
}
variable "ops_oncall_email" {
  type        = string
  default     = ""
  description = "On-call escalation email."
}
variable "admin_email_address" {
  type        = string
  default     = ""
  description = "Worker ops notifications (must match production validation)."
}

# --- Xero (optional OAuth; all three must be set together in app env) ---
variable "xero_client_id" {
  type      = string
  default   = ""
  sensitive = true
}
variable "xero_client_secret" {
  type      = string
  default   = ""
  sensitive = true
}
variable "xero_redirect_uri" {
  type        = string
  default     = ""
  description = "OAuth redirect URI registered in Xero — must be the **web** app callback (e.g. https://lax.bid/admin/integrations/xero/callback), not the API host."
}
variable "xero_webhook_key" {
  type      = string
  default   = ""
  sensitive = true
}
variable "xero_default_revenue_account_code" {
  type    = string
  default = "200"
}
variable "xero_default_tax_type" {
  type    = string
  default = "NONE"
}
variable "xero_invoice_due_days" {
  type    = string
  default = "14"
}
variable "xero_invoice_blocking" {
  type        = string
  default     = "false"
  description = "When \"true\", a Xero invoice failure blocks buyer checkout (503). Default false: checkout proceeds and invoices backfill via retry-xero-invoice-creation cron."
}
variable "xero_post_connect_web_redirect" {
  type        = string
  default     = ""
  description = "Browser redirect after Xero OAuth (e.g. https://lax.bid/admin/integrations/xero)."
}
variable "xero_use_legal_entity_contact" {
  type        = string
  default     = "false"
  description = "When \"true\", buyer AR contacts use legal_entity.xero_contact_id."
}
variable "xero_payout_bill_account_code" {
  type    = string
  default = "400"
}

# --- Auth hardening (auth-hardening branch) ---

variable "auth_dek_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "32-byte DEK for envelope-encrypting OAuth tokens and 2FA secrets at rest. Hex (64 chars) or base64url (44 chars). Required in NODE_ENV=production. Generate: openssl rand -hex 32"
}

variable "turnstile_secret_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Cloudflare Turnstile secret key. When set, sign-in, register, and forgot-password require a valid widget token. Obtain from dash.cloudflare.com → Turnstile → Create site."
}

variable "turnstile_site_key" {
  type        = string
  default     = ""
  description = "Cloudflare Turnstile public site key (rendered by the browser widget). Obtain alongside turnstile_secret_key."
}

variable "verify_origin" {
  type        = string
  default     = "true"
  description = "When \"true\", mutating non-auth requests must carry an Origin/Referer matching WEB_ORIGIN."
  validation {
    condition     = contains(["true", "false"], var.verify_origin)
    error_message = "verify_origin must be \"true\" or \"false\"."
  }
}

variable "ssr_trusted_origins" {
  type        = string
  default     = ""
  description = "Optional comma-separated extra origins trusted by verify-origin for SSR server-side requests (e.g. when DO App Platform internal routing differs from WEB_ORIGIN). Empty means only WEB_ORIGIN is trusted."
}

variable "csp_enforce" {
  type        = string
  default     = "0"
  description = "Set to \"1\" to flip Content-Security-Policy from report-only to enforcing on apps/web."
  validation {
    condition     = contains(["0", "1"], var.csp_enforce)
    error_message = "csp_enforce must be \"0\" or \"1\"."
  }
}

variable "next_public_csp_report_uri" {
  type        = string
  default     = ""
  description = "Optional CSP violation report endpoint (e.g. https://o123.ingest.sentry.io/api/456/security/?sentry_key=…)."
}

# --- Analytics (Google Tag Manager) ---

variable "next_public_gtm_id" {
  type        = string
  default     = ""
  description = "Google Tag Manager container ID (e.g. GTM-W6K4N67Z). GA4 is configured inside GTM. Empty disables analytics."
}

variable "next_public_ga4_measurement_id" {
  type        = string
  default     = "G-GDG4D2YELR"
  description = "Public GA4 measurement ID used to select the matching first-party session cookie."
}

variable "marketing_attribution_enabled" {
  type        = string
  default     = "false"
  description = "Authoritative API kill switch for consented UTM persistence and event enrichment."
}

variable "next_public_marketing_attribution_enabled" {
  type        = string
  default     = "false"
  description = "Build-time web flag for consented UTM capture. Keep aligned with marketing_attribution_enabled."
}

variable "meta_pixel_id" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Meta Pixel ID for Conversions API."
}

variable "meta_capi_access_token" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Meta Conversions API access token."
}

variable "meta_capi_test_event_code" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Optional Meta test event code for Events Manager validation."
}

variable "ga4_measurement_id" {
  type        = string
  default     = ""
  description = "GA4 measurement ID for server-side Measurement Protocol (sGTM publisher). Required when marketing events are enabled."
}

# ─── ATG White Label (GAP API) ──────────────────────────────────────────────
# Sync stays off until ATG supplies production ids; see auction docs/integrations/atg.md.

variable "atg_sync_enabled" {
  type        = string
  default     = "false"
  description = "When \"true\", the API enqueues and the worker runs atg-sync jobs. Requires the ATG ids and credentials below."
  validation {
    condition     = contains(["true", "false"], var.atg_sync_enabled)
    error_message = "atg_sync_enabled must be \"true\" or \"false\"."
  }
}

variable "atg_api_base_url" {
  type        = string
  default     = "https://api.globalauctionplatform.com"
  description = "GAP API origin. Production only; the staging origin is still to be confirmed by ATG."
}

variable "atg_api_username" {
  type        = string
  default     = ""
  sensitive   = true
  description = "GAP API Basic auth username issued by ATG."
}

variable "atg_api_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "GAP API Basic auth password issued by ATG."
}

variable "atg_client_id" {
  type        = string
  default     = ""
  description = "ATG ClientId GUID for LAX (optional when the API user is bound to one client)."
}

variable "atg_platform_code" {
  type        = string
  default     = ""
  description = "ATG PlatformCode for the LAX White Label."
}

variable "atg_increment_set_id" {
  type        = string
  default     = ""
  description = "ATG IncrementSetId GUID applied to every auction."
}

variable "atg_default_category" {
  type        = string
  default     = ""
  description = "ATG CategoryName sent on each auction listing."
}

variable "atg_white_label_base_url" {
  type        = string
  default     = ""
  description = "Public White Label origin linked from the admin ATG tab. Empty hides the link."
}

# --- Rollout switches carried over from the release-line spec (main still reads them). ---
variable "strict_bid_eligibility_enabled" {
  type        = bool
  default     = false
  description = "STRICT_BID_ELIGIBILITY_ENABLED on web, api and worker: verified email and approved KYC for every self-service bid. Keep the three aligned."
}

variable "kyc_onboarding_enabled" {
  type        = bool
  default     = false
  description = "KYC_ONBOARDING_ENABLED on web: post-verify KYC onboarding and proactive prompts."
}

variable "full_buyer_onboarding_enabled" {
  type        = bool
  default     = false
  description = "FULL_BUYER_ONBOARDING_ENABLED on web: the one-time interests and recommendations flow."
}

variable "marketing_prompts_enabled" {
  type        = bool
  default     = false
  description = "MARKETING_PROMPTS_ENABLED on web: contextual selling and guest-signup prompts."
}

# --- Storefront launch (Shop, LAX Admin, lax.art). ---
variable "storefronts_public" {
  type        = bool
  default     = false
  description = "Attach shop.lax.art, admin.shop.lax.art and www.thelax.art to the app, route their identity and webhook paths, and link them from Bid and LAX Account. False keeps the storefront components running on the private network only."
}

variable "production_migration_through" {
  type        = string
  default     = ""
  description = "PRODUCTION_MIGRATION_THROUGH for the migrate PRE_DEPLOY job (see packages/db/src/production-migration-ceiling.ts). Empty leaves the migrator default."
}

# --- Identity ---
variable "enable_auth_ssf_delivery" {
  type        = string
  default     = "false"
  description = "SSF_DELIVERY_ENABLED on auth. Keep false until the SSF receiver runbook has passed on production."

  validation {
    condition     = contains(["true", "false"], var.enable_auth_ssf_delivery)
    error_message = "enable_auth_ssf_delivery must be the string \"true\" or \"false\"."
  }
}

# --- Per-component image tags. Empty inherits app_image_tag (the cutover SHA). ---
variable "shop_identity_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-prod-shop-identity (shop-identity and art-identity). Empty inherits app_image_tag."
}
variable "shop_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-prod-shop. Empty inherits app_image_tag."
}
variable "shop_api_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-prod-shop-api. Empty inherits app_image_tag."
}
variable "shop_admin_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-prod-shop-admin. Empty inherits app_image_tag."
}
variable "account_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-prod-account. Empty inherits app_image_tag."
}
variable "art_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-prod-art. Empty inherits app_image_tag."
}

# --- Shop and lax.art feature flags not covered above ---
variable "shop_connect_transfers_enabled" {
  type        = string
  default     = "false"
  description = "SHOP_CONNECT_TRANSFERS_ENABLED: automatic Connect transfers for due payouts."
  validation {
    condition     = contains(["true", "false"], var.shop_connect_transfers_enabled)
    error_message = "shop_connect_transfers_enabled must be \"true\" or \"false\"."
  }
}
variable "shop_editorial_enabled" {
  type        = string
  default     = "false"
  description = "SHOP_EDITORIAL_ENABLED on shop-api (public editorial reads, admin editorial CRUD, general enquiries)."
  validation {
    condition     = contains(["true", "false"], var.shop_editorial_enabled)
    error_message = "shop_editorial_enabled must be \"true\" or \"false\"."
  }
}
variable "art_editorial_enabled" {
  type        = string
  default     = "false"
  description = "ART_EDITORIAL_ENABLED on art (exhibitions, stories, hubs, visit, home placements)."
  validation {
    condition     = contains(["true", "false"], var.art_editorial_enabled)
    error_message = "art_editorial_enabled must be \"true\" or \"false\"."
  }
}

# Consumer-law policy values for London Art Exchange Ltd. Confirm with the owner before step 2.
variable "shop_vat_standard_rate_bp" {
  type        = string
  default     = "2000"
  description = "SHOP_VAT_STANDARD_RATE_BP: UK standard VAT in basis points (2000 = 20%)."
}
variable "shop_cancellation_days_after_possession" {
  type        = string
  default     = "14"
  description = "SHOP_CANCELLATION_DAYS_AFTER_POSSESSION: distance-selling cancellation window in days."
}
variable "shop_personalised_goods_cancellation_exempt" {
  type        = string
  default     = "false"
  description = "SHOP_PERSONALISED_GOODS_CANCELLATION_EXEMPT: exempt personalised goods from the cancellation right."
  validation {
    condition     = contains(["true", "false"], var.shop_personalised_goods_cancellation_exempt)
    error_message = "shop_personalised_goods_cancellation_exempt must be \"true\" or \"false\"."
  }
}

# --- Stripe (Shop and lax.art, London Art Exchange Ltd account) ---
variable "stripe_shop_secret_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe restricted secret key for Shop Checkout. Required once storefronts_public is true; until then shop-api runs with checkout disabled."
}
variable "stripe_shop_publishable_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Publishable key for Shop/lax.art Connect.js. When empty, falls back to stripe_publishable_key."
}
variable "stripe_shop_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Shop webhook signing secret (whsec_...) for checkout.session events. Required once storefronts_public is true."
}
variable "stripe_shop_connect_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Signing secret for the Shop Connect endpoint (https://shop.lax.art/webhooks/stripe/connect), distinct from Bid api Connect webhooks."
}
variable "stripe_shop_connect_platform_key" {
  type        = string
  default     = "lax_art"
  description = "STRIPE_SHOP_CONNECT_PLATFORM_KEY on shop-api. Production payouts require lax_art."
  validation {
    condition     = contains(["bid_sandbox", "lax_art"], var.stripe_shop_connect_platform_key)
    error_message = "stripe_shop_connect_platform_key must be bid_sandbox or lax_art."
  }
}

# --- Zoho CRM (worker). Delivery stays off until all three OAuth secrets are set. ---
variable "zoho_crm_sync_mode" {
  type        = string
  default     = "off"
  description = "Zoho CRM delivery mode on the production worker when OAuth is configured."
  validation {
    condition     = contains(["off", "dry_run", "canary", "live"], var.zoho_crm_sync_mode)
    error_message = "zoho_crm_sync_mode must be off, dry_run, canary, or live."
  }
}
variable "zoho_crm_enabled_event_types" {
  type        = string
  default     = ""
  description = "Comma-separated domain event types allowlisted for Zoho CRM."
}
variable "zoho_crm_auction_pipeline" {
  type        = string
  default     = ""
  description = "Deals pipeline API name for platform auction/shop deals."
}
variable "zoho_crm_deal_stage_lot_won" {
  type        = string
  default     = ""
  description = "Deal stage when bid.lot_won creates a deal."
}
variable "zoho_crm_deal_stage_payment_captured" {
  type        = string
  default     = ""
  description = "Deal stage when payment.captured fires."
}
variable "zoho_crm_deal_stage_payment_refunded" {
  type        = string
  default     = ""
  description = "Deal stage when payment.refunded fires."
}
variable "zoho_crm_deal_stage_shop_paid" {
  type        = string
  default     = ""
  description = "Deal stage when shop.order.paid creates a deal."
}
variable "zoho_crm_lead_conversion_enabled" {
  type        = string
  default     = "false"
  description = "When true, convert Lead to Contact on lot win."
  validation {
    condition     = contains(["true", "false"], var.zoho_crm_lead_conversion_enabled)
    error_message = "zoho_crm_lead_conversion_enabled must be \"true\" or \"false\"."
  }
}
