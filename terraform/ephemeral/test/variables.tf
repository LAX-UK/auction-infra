variable "ops_alert_email" {
  type        = string
  default     = ""
  description = "Verified team email in DigitalOcean for DB monitor + uptime alert notifications. Empty skips those alert resources."
}

variable "digitalocean_project_id" {
  type        = string
  default     = ""
  description = "Override DO project UUID. If empty: use persistent-test remote output, else lookup by API name lax-test-project."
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

variable "app_private_network" {
  type        = bool
  default     = false
  description = "Private networking for the test app. When true, the app joins the Postgres cluster's VPC (default-lon1) and its own runtime connections (all DATABASE_URL* variables, REDIS_URL, and the in-app migrate job) use the clusters' private hostnames. Outputs and the postgresql provider used by CI keep the public hosts. Any change redeploys the app. To roll back, first switch the database firewalls off, then set this back to false and apply. Switch the firewalls off before the private network: while a firewall trusts only the egress addresses, switching the private network off would shut the app out, and the app rule does not admit the app."
}

# Prebuilt-image deploys. Default "github" keeps build-on-DO so this change is inert.
# Set to "image" only after DOCR exists and CI has pushed every image. See BOOTSTRAP.md.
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

variable "enable_auth_ssf_delivery" {
  description = "Enable the staging Auth SSF delivery worker after receiver verification"
  type        = string
  default     = "false"

  validation {
    condition     = contains(["true", "false"], var.enable_auth_ssf_delivery)
    error_message = "enable_auth_ssf_delivery must be the string \"true\" or \"false\"."
  }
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

variable "web_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for the web component. Empty inherits app_image_tag."

  validation {
    condition     = var.web_image_tag == "" || can(regex("^[0-9a-f]{40}$", var.web_image_tag))
    error_message = "web_image_tag must be empty or a 40-character lowercase git SHA."
  }
}

variable "api_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for the api component. Empty inherits app_image_tag."

  validation {
    condition     = var.api_image_tag == "" || can(regex("^[0-9a-f]{40}$", var.api_image_tag))
    error_message = "api_image_tag must be empty or a 40-character lowercase git SHA."
  }
}

variable "ws_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for the ws component. Empty inherits app_image_tag."

  validation {
    condition     = var.ws_image_tag == "" || can(regex("^[0-9a-f]{40}$", var.ws_image_tag))
    error_message = "ws_image_tag must be empty or a 40-character lowercase git SHA."
  }
}

variable "worker_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for the worker component. Empty inherits app_image_tag."

  validation {
    condition     = var.worker_image_tag == "" || can(regex("^[0-9a-f]{40}$", var.worker_image_tag))
    error_message = "worker_image_tag must be empty or a 40-character lowercase git SHA."
  }
}

variable "migrate_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for the migrate component. Empty inherits app_image_tag."

  validation {
    condition     = var.migrate_image_tag == "" || can(regex("^[0-9a-f]{40}$", var.migrate_image_tag))
    error_message = "migrate_image_tag must be empty or a 40-character lowercase git SHA."
  }
}

variable "auth_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for the auth component. Empty inherits app_image_tag."

  validation {
    condition     = var.auth_image_tag == "" || can(regex("^[0-9a-f]{40}$", var.auth_image_tag))
    error_message = "auth_image_tag must be empty or a 40-character lowercase git SHA."
  }
}

variable "shop_identity_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-test-shop-identity. Empty inherits app_image_tag or environment."
}

variable "shop_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-test-shop. Empty inherits app_image_tag or environment."
}

variable "shop_api_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-test-shop-api. Empty inherits app_image_tag or environment."
}

variable "shop_admin_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-test-shop-admin. Empty inherits app_image_tag or environment."
}

variable "account_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-test-account. Empty inherits app_image_tag or environment."
}

variable "art_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR tag for lax-test-art. Empty inherits app_image_tag or environment."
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
variable "zoho_books_org_config" {
  type        = string
  default     = ""
  sensitive   = true
  description = "ZOHO_BOOKS_ORG_CONFIG JSON (api, worker). Empty: accounting does not run. Invalid JSON stops the worker at start-up, so validate it first (pnpm books:validate-org-config in the monorepo)."
}
variable "zoho_books_notice_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "ZOHO_BOOKS_NOTICE_SECRET (api): the Zoho Books workflow webhook signing secret. Empty: the notice route refuses every notice."
}
variable "zoho_crm_sync_mode" {
  type        = string
  default     = "dry_run"
  description = "Zoho CRM delivery mode on the test worker when OAuth is configured."
  validation {
    condition     = contains(["off", "dry_run", "canary", "live"], var.zoho_crm_sync_mode)
    error_message = "zoho_crm_sync_mode must be off, dry_run, canary, or live."
  }
}
variable "zoho_artwork_sync_mode" {
  type        = string
  default     = "off"
  description = "Zoho Products to artwork register sync mode on the test worker; forced to off unless Zoho OAuth is configured."
  validation {
    condition     = contains(["off", "dry_run", "live"], var.zoho_artwork_sync_mode)
    error_message = "zoho_artwork_sync_mode must be off, dry_run, or live."
  }
}
variable "zoho_artwork_writeback_mode" {
  type        = string
  default     = "off"
  description = "Artwork register to Zoho Products write-back mode on the test worker; forced to off unless Zoho OAuth is configured."
  validation {
    condition     = contains(["off", "dry_run", "live"], var.zoho_artwork_writeback_mode)
    error_message = "zoho_artwork_writeback_mode must be off, dry_run, or live."
  }
}
variable "zoho_artwork_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Shared secret (32+ characters) the Zoho workflow sends as X-LAX-Webhook-Secret to the API. Empty leaves the route answering 503."
}
variable "zoho_crm_enabled_event_types" {
  type        = string
  default     = "user.registered"
  description = "Comma-separated domain event types allowlisted for Zoho CRM on test."
}
variable "zoho_crm_auction_pipeline" {
  type        = string
  default     = ""
  description = "Deals pipeline API name for platform auction/shop deals (e.g. LAX Platform)."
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

variable "zoho_crm_lead_status_new" {
  type        = string
  default     = "New (Unassigned)"
  description = "Zoho CRM Lead Status picklist value for new website leads. The Zoho sandbox calls it \"New\"."
  validation {
    condition     = trimspace(var.zoho_crm_lead_status_new) != ""
    error_message = "zoho_crm_lead_status_new must not be empty."
  }
}

variable "alerts_send_mode" {
  type        = string
  default     = "off"
  description = "Alert emails on the test worker and shop-api: off sends nothing, dry_run records what would be sent, on sends."
  validation {
    condition     = contains(["off", "dry_run", "on"], var.alerts_send_mode)
    error_message = "alerts_send_mode must be off, dry_run, or on."
  }
}

variable "email_from_by_product" {
  type        = string
  default     = ""
  description = "Per-product From headers for the test worker as JSON, e.g. {\"shop\":\"LAX Shop <no-reply@mail.test.lax.bid>\"}. Empty uses the verified test sender under each product's display name."
  validation {
    condition     = trimspace(var.email_from_by_product) == "" || can(jsondecode(var.email_from_by_product))
    error_message = "email_from_by_product must be empty or a JSON object."
  }
}

# --- Email pipeline (Postmark transactional + Zoho Campaigns newsletter push) ---
# Test sends through the isolated Postmark test server / mail.test.lax.bid domain.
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
  default     = "London Auction Xchange <no-reply@mail.test.lax.bid>"
  description = "Default From header for transactional/notification mail. This is the LAX Bid sender: its display name is the Bid entity, London Auction Xchange (LTD). Shop and lax.art send as London Art Exchange Ltd products via email_from_by_product."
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
  default     = "false"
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

variable "brevo_webhook_secret" {
  type        = string
  default     = "test-stack-brevo-webhook-disabled"
  sensitive   = true
  description = "Placeholder for apps/api NODE_ENV=production check; Brevo sync is disabled on test (MARKETING_CONTACT_SYNC_PROVIDER=none)."
}

# --- Stripe + internal jobs + KYC + ops (apps/api, apps/worker) ---
variable "stripe_secret_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe secret key (sk_test_… in test)."
}
variable "stripe_publishable_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe publishable key (pk_test_… in test)."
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
variable "stripe_shop_secret_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe restricted secret key for Shop Checkout (sk_test_… in test)."
}
variable "stripe_shop_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Stripe Shop webhook signing secret (whsec_…) for checkout.session events."
}
variable "stripe_shop_connect_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Signing secret for the Shop Connect endpoint (https://test-shop.lax.bid/webhooks/stripe/connect), distinct from Bid api Connect webhooks."
}
variable "stripe_shop_publishable_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "pk_test_… for Shop/lax.art Connect.js on shop-api. When empty, falls back to stripe_publishable_key (Bid shared-account phase)."
}
variable "stripe_shop_connect_platform_key" {
  type        = string
  default     = "bid_sandbox"
  description = "STRIPE_SHOP_CONNECT_PLATFORM_KEY on shop-api (bid_sandbox | lax_art)."
  validation {
    condition     = contains(["bid_sandbox", "lax_art"], var.stripe_shop_connect_platform_key)
    error_message = "stripe_shop_connect_platform_key must be bid_sandbox or lax_art."
  }
}

# --- Shop V1 feature flags (apps/shop-api) ---
variable "shop_portal_ownership_enabled" {
  type        = string
  default     = "true"
  description = "SHOP_PORTAL_OWNERSHIP_ENABLED — owner portal /v1/me/* routes."
  validation {
    condition     = contains(["true", "false"], var.shop_portal_ownership_enabled)
    error_message = "shop_portal_ownership_enabled must be \"true\" or \"false\"."
  }
}
variable "shop_admin_enabled" {
  type        = string
  default     = "true"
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
variable "shop_connect_transfers_enabled" {
  type        = string
  default     = "false"
  description = "SHOP_CONNECT_TRANSFERS_ENABLED — automatic Connect transfers for due payouts."
  validation {
    condition     = contains(["true", "false"], var.shop_connect_transfers_enabled)
    error_message = "shop_connect_transfers_enabled must be \"true\" or \"false\"."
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
  description = "Shared secret for worker → API internal cron (min 32 chars). Auto-generated if empty."
}
variable "kyc_threshold_amount" {
  type        = string
  default     = "1000"
  description = "KYC threshold in major currency units."
}
variable "kyc_threshold_currency" {
  type        = string
  default     = "GBP"
  description = "ISO 4217 currency code for KYC threshold."
}

variable "sof_threshold_amount" {
  type        = string
  default     = "9000"
  description = "Source-of-funds threshold in major GBP units. Shared by api and worker; matches the app default."
}
variable "sof_threshold_currency" {
  type        = string
  default     = "GBP"
  description = "ISO 4217 currency code for the source-of-funds threshold (the rule is a fixed GBP figure)."
}
variable "sof_approval_validity_days" {
  type        = string
  default     = "365"
  description = "Days an approved source-of-funds case stays valid. Shared by api and worker."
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
  default     = "mailto:admin@test.lax.bid"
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
  default     = "LAX Events Test <no-reply@mail.test.lax.bid>"
  description = "From header for synchronous API mail via Postmark (onsite passes, membership invites). INVITE_EMAIL_FROM; falls back to EMAIL_FROM in app code when unset."
}

variable "ops_support_email" {
  type        = string
  default     = ""
  description = "Support inbox for ops alerts (only required when APP_ENV=production)."
}
variable "ops_oncall_email" {
  type        = string
  default     = ""
  description = "On-call escalation email (only required when APP_ENV=production)."
}
variable "admin_email_address" {
  type        = string
  default     = ""
  description = "Worker ops notifications (only required when APP_ENV=production)."
}

# --- Xero (optional OAuth; all three must be set together in app env) ---
variable "xero_client_id" {
  type      = string
  default   = ""
  sensitive = true
}
variable "xero_token_dek_key" {
  description = "Key that seals Xero OAuth tokens at rest (64 hex chars, openssl rand -hex 32). The api refuses to start without it when xero_client_id is set. Never rotate in place: see docs/security/secrets-management.md in the monorepo."
  type        = string
  default     = ""
  sensitive   = true
  validation {
    condition     = var.xero_token_dek_key == "" || can(regex("^[0-9a-fA-F]{64}$", var.xero_token_dek_key))
    error_message = "xero_token_dek_key must be empty or 64 hex characters."
  }
}
variable "xero_client_secret" {
  type      = string
  default   = ""
  sensitive = true
}
variable "xero_redirect_uri" {
  type        = string
  default     = ""
  description = "OAuth redirect URI registered in Xero — must be the **web** app callback (e.g. https://test.lax.bid/admin/integrations/xero/callback), not the API host."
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
variable "xero_invoice_blocking" {
  type        = string
  default     = "false"
  description = "When \"true\", a Xero invoice failure blocks buyer checkout (503). Default false: checkout proceeds and invoices backfill via retry-xero-invoice-creation cron."
}
variable "xero_post_connect_web_redirect" {
  type        = string
  default     = ""
  description = "Browser redirect after Xero OAuth (e.g. https://test.lax.bid/admin/integrations/xero)."
}
variable "xero_use_legal_entity_contact" {
  type    = string
  default = "false"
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

# ─── ATG White Label (GAP API) ──────────────────────────────────────────────
# Sync stays off until the test environment has ATG ids and credentials; see auction docs/integrations/atg.md.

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
  description = "GAP API origin. The staging origin is still to be confirmed by ATG."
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

variable "atg_artist_placement" {
  type        = string
  default     = "description"
  description = "Where the artist's name goes on ATG lots: description, title_prefix (title only) or title_and_description."
  validation {
    condition     = contains(["description", "title_prefix", "title_and_description"], var.atg_artist_placement)
    error_message = "atg_artist_placement must be \"description\", \"title_prefix\" or \"title_and_description\"."
  }
}

variable "atg_white_label_base_url" {
  type        = string
  default     = ""
  description = "Public White Label origin linked from the admin ATG tab. Empty hides the link."
}

variable "terraform_spaces_access_key_id" {
  description = "Spaces key Terraform uses to manage test buckets (full access; never given to an app)"
  type        = string
  sensitive   = true
  default     = ""
}

variable "terraform_spaces_secret_access_key" {
  description = "Secret for terraform_spaces_access_key_id"
  type        = string
  sensitive   = true
  default     = ""
}

# --- Staff inboxes (TJ-5) ----------------------------------------------------------------------
# Empty leaves the app default (or no alert email). Set real test inboxes with TF_VAR_* only.
variable "bid_enquiry_notification_email" {
  type        = string
  default     = ""
  description = "BID_ENQUIRY_NOTIFICATION_EMAIL on the test api: staff inbox told of new contact-form enquiries. Empty sends no alert (the work inbox still lists them)."
}
variable "shop_enquiry_notification_email" {
  type        = string
  default     = ""
  description = "SHOP_ENQUIRY_NOTIFICATION_EMAIL on test shop-api: staff inbox told of new Shop enquiries. Empty sends no alert."
}
variable "collection_booking_email" {
  type        = string
  default     = ""
  description = "COLLECTION_BOOKING_EMAIL on the test api: where buyers email to book a collection. Empty uses the site contact address."
}
variable "collection_organizer_email" {
  type        = string
  default     = ""
  description = "COLLECTION_ORGANIZER_EMAIL on the test worker: organizer of collection calendar invites. Empty uses the app default (collections@lax.bid)."
}
variable "collection_organizer_name" {
  type        = string
  default     = "London Auction Xchange"
  description = "COLLECTION_ORGANIZER_NAME on the test worker: display name on collection calendar invites (the Bid entity)."
}

# --- Zoho artwork stock location (ZI-6) --------------------------------------------------------
variable "zoho_artwork_location_mode" {
  type        = string
  default     = "dry_run"
  description = "ZOHO_ARTWORK_LOCATION_MODE on the test worker (the artwork's stock location written to Zoho CRM Products.LAX_Location). Forced to off while the Zoho OAuth trio is unset (the worker requires it when not off)."
  validation {
    condition     = contains(["off", "dry_run", "live"], var.zoho_artwork_location_mode)
    error_message = "zoho_artwork_location_mode must be off, dry_run, or live."
  }
}

# --- Zoho LAX listing sync and QC-ready (ZO-LL-ENV, ZC-3) --------------------------------------
variable "zoho_artwork_listing_mode" {
  type        = string
  default     = "dry_run"
  description = "ZOHO_ARTWORK_LISTING_MODE on the test worker. Forced to off while the Zoho OAuth trio is unset (the worker requires it when not off)."
  validation {
    condition     = contains(["off", "dry_run", "live"], var.zoho_artwork_listing_mode)
    error_message = "zoho_artwork_listing_mode must be off, dry_run, or live."
  }
}
variable "zoho_fulfilment_mirror_mode" {
  type        = string
  default     = "dry_run"
  description = "ZOHO_FULFILMENT_MIRROR_MODE on the test worker (Shop orders, framing and dispatch mirrored to Zoho CRM). Forced to off while the Zoho OAuth trio is unset (the worker requires it when not off)."
  validation {
    condition     = contains(["off", "dry_run", "live"], var.zoho_fulfilment_mirror_mode)
    error_message = "zoho_fulfilment_mirror_mode must be off, dry_run, or live."
  }
}
variable "zoho_qc_ready_mode" {
  type        = string
  default     = "off"
  description = "ZOHO_QC_READY_MODE on the test worker. Default off; dry_run logs only. Forced to off while the Zoho OAuth trio is unset."
  validation {
    condition     = contains(["off", "dry_run", "live"], var.zoho_qc_ready_mode)
    error_message = "zoho_qc_ready_mode must be off, dry_run, or live."
  }
}
variable "zoho_qc_webhook_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "ZOHO_QC_WEBHOOK_SECRET on the test api (at least 32 characters). Empty leaves it unset. Supply via TF_VAR_zoho_qc_webhook_secret."
  validation {
    condition     = trimspace(var.zoho_qc_webhook_secret) == "" || length(var.zoho_qc_webhook_secret) >= 32
    error_message = "zoho_qc_webhook_secret must be empty or at least 32 characters."
  }
}

# --- LAX Admin (shop-admin) -------------------------------------------------------------------
variable "lax_admin_crm_record_url_template" {
  type        = string
  default     = ""
  description = "LAX_ADMIN_CRM_RECORD_URL_TEMPLATE on test shop-admin, with {module} and {recordId}, e.g. https://crm.zoho.eu/crm/<org>/tab/{module}/{recordId}. Empty hides \"Open in CRM\"."
}

# --- Sentry DSNs for Account and LAX Admin ------------------------------------------------------
# These apps have no project in the sentry/test layer yet; the DSN comes from the GitHub secrets
# SENTRY_DSN_ACCOUNT / SENTRY_DSN_ADMIN (the same ones the image build bakes in) as TF_VAR_*.
variable "sentry_dsn_account" {
  type        = string
  default     = ""
  sensitive   = true
  description = "SENTRY_DSN_ACCOUNT runtime DSN for the test account app. Used when the sentry/test state has no account project."
}
variable "sentry_dsn_admin" {
  type        = string
  default     = ""
  sensitive   = true
  description = "SENTRY_DSN_ADMIN runtime DSN for the test shop-admin (LAX Admin) app. Used when the sentry/test state has no shop-admin project."
}

# --- White-label auction sign-in (apps/auth/src/atg-sso). Off until atg_sso_enabled = "true". ---

variable "atg_sso_enabled" {
  type        = string
  default     = "false"
  description = "When \"true\", the auth service serves /account/authorise/ and /account/logout/ for the LAX Auctions white-label site."
  validation {
    condition     = contains(["true", "false"], var.atg_sso_enabled)
    error_message = "atg_sso_enabled must be \"true\" or \"false\"."
  }
  validation {
    condition = var.atg_sso_enabled == "false" || (
      var.atg_sso_shared_secret != "" &&
      var.atg_sso_issuer != "" &&
      var.atg_sso_tenant_id != "" &&
      startswith(var.atg_sso_identity_url, "https://")
    )
    error_message = "atg_sso_enabled = \"true\" needs atg_sso_shared_secret, atg_sso_issuer, atg_sso_tenant_id and an https atg_sso_identity_url; the auth service refuses to start without them."
  }
}

variable "atg_sso_shared_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "HS256 shared secret agreed with ATG for white-label sign-in tokens."
}

variable "atg_sso_secret_encoding" {
  type        = string
  default     = "utf8"
  description = "How the shared secret becomes key bytes: \"utf8\" (as written) or \"hex\" (hex-decoded). Confirm with ATG."
  validation {
    condition     = contains(["utf8", "hex"], var.atg_sso_secret_encoding)
    error_message = "atg_sso_secret_encoding must be \"utf8\" or \"hex\"."
  }
}

variable "atg_sso_issuer" {
  type        = string
  default     = "LAX2026SSO"
  description = "Token issuer agreed with ATG (iss claim)."
}

variable "atg_sso_tenant_id" {
  type        = string
  default     = "auctions.lax.bid"
  description = "ATG white-label tenant id; authorise requests for any other tenant are refused. Taken from ATG's live sign-in redirect; ATG to confirm."
}

variable "atg_sso_identity_url" {
  type        = string
  default     = "https://secure-login.globalauctionplatform.com"
  description = "ATG Marketplace Identity base URL (https); tokens are sent to {url}/signin-sso. Taken from ATG's live sign-in redirect; ATG to confirm."
}

variable "atg_sso_return_hosts" {
  type        = string
  default     = "auctions.lax.bid"
  description = "Comma-separated hosts a white-label sign-in may return to and a sign-out may go back to."
}

variable "app_egress_ips" {
  type        = list(string)
  default     = []
  sensitive   = true
  description = "The app's VPC egress private addresses, read after the app joins the VPC (app_private_network = true). Used as the database firewalls' standing rule in place of the app rule. Empty keeps the app rule. Sensitive so the addresses stay out of logs. Verify they are stable across redeploys and belong to this app alone before use, and refresh them after a down/up or an app recreation (docs/design/database-trusted-sources.md). Has no effect while the firewalls are switched off."

  validation {
    condition     = nonsensitive(length(var.app_egress_ips)) == 0 || var.app_private_network
    error_message = "app_egress_ips may be set only while app_private_network is true: the egress addresses are VPC addresses, and the app has none outside the VPC."
  }
}

variable "bootstrap_trusted_ips" {
  type        = list(string)
  default     = []
  sensitive   = true
  description = "Address of the job that creates the database firewalls, so it keeps access after its own apply. Used at creation only. Empty means none. Has no effect while the firewalls are switched off."
}

variable "enquiry_inbound_replies_enabled" {
  type        = bool
  default     = false
  description = "ENQUIRY_INBOUND_REPLIES_ENABLED on the test api: file clients' emailed replies on their enquiry. Needs the three values below."
}
variable "enquiry_staff_replies_enabled" {
  type        = bool
  default     = false
  description = "ENQUIRY_STAFF_REPLIES_ENABLED on the test api: staff answer enquiries from Bid admin by email. Only takes effect while enquiry_inbound_replies_enabled is true."
}
variable "enquiry_reply_to_address" {
  type        = string
  default     = ""
  description = "ENQUIRY_REPLY_TO_ADDRESS on the test api: the Postmark inbound mailbox replies go to (e.g. replies@<inbound domain>)."
}
variable "enquiry_reply_token_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "ENQUIRY_REPLY_TOKEN_SECRET on the test api: HMAC key for per-thread reply addresses, 32+ characters."
}
variable "postmark_inbound_webhook_basic_auth" {
  type        = string
  default     = ""
  sensitive   = true
  description = "POSTMARK_INBOUND_WEBHOOK_BASIC_AUTH on the test api: user:password Postmark sends on /webhooks/postmark/inbound; not the delivery webhook's."
}
