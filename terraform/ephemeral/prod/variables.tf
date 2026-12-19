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

variable "app_private_network" {
  type        = bool
  default     = false
  description = "Private networking for the prod app. When true, the app joins the Postgres cluster's VPC (default-lon1) and its own runtime connections (all DATABASE_URL* variables, REDIS_URL, and the in-app migrate job) use the clusters' private hostnames. Outputs, the postgresql provider and the rbac module keep the public hosts. Any change redeploys the app. To roll back, first switch the database firewalls off, then set this back to false and apply. Switch the firewalls off before the private network: while a firewall trusts only the egress addresses, switching the private network off would shut the app out, and the app rule does not admit the app. An owner-approved change on prod."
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
variable "enquiry_inbound_replies_enabled" {
  type        = bool
  default     = false
  description = "ENQUIRY_INBOUND_REPLIES_ENABLED on the prod api: file clients' emailed replies on their enquiry. Needs the three values below."
}
variable "enquiry_staff_replies_enabled" {
  type        = bool
  default     = false
  description = "ENQUIRY_STAFF_REPLIES_ENABLED on the prod api: staff answer enquiries from Bid admin by email. Only takes effect while enquiry_inbound_replies_enabled is true."
}
variable "enquiry_reply_to_address" {
  type        = string
  default     = ""
  description = "ENQUIRY_REPLY_TO_ADDRESS on the prod api: the Postmark inbound mailbox replies go to (replies@reply.lax.bid)."
}
variable "enquiry_reply_token_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "ENQUIRY_REPLY_TOKEN_SECRET on the prod api: HMAC key for per-thread reply addresses, 32+ characters."
}
variable "postmark_inbound_webhook_basic_auth" {
  type        = string
  default     = ""
  sensitive   = true
  description = "POSTMARK_INBOUND_WEBHOOK_BASIC_AUTH on the prod api: user:password Postmark sends on /webhooks/postmark/inbound; not the delivery webhook's."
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
  description = "When true, hides the organisation module on production web and API (NEXT_PUBLIC_FORCE_ORG_MODULE / FORCE_ORG_MODULE kill switches). The live spec has it hidden; the cutover sets ORG_MODULE_HIDDEN=false in window step W7, once the organisation flows pass end to end."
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

# --- Shop V1 feature flags (apps/shop-api; wire env when shop-api is deployed to prod) ---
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
  # Main's api refuses fewer than 48 characters in production (apps/api/src/env.ts).
  validation {
    condition     = var.check_in_token_secret == "" || length(var.check_in_token_secret) >= 48
    error_message = "check_in_token_secret must be empty (generated in state) or at least 48 characters (GitHub prod secret CHECK_IN_TOKEN_SECRET)."
  }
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
variable "xero_token_dek_key" {
  description = "Key that seals Xero OAuth tokens at rest (64 hex chars, openssl rand -hex 32). The api refuses to start without it when xero_client_id is set. Never rotate in place: see docs/security/secrets-management.md in the monorepo."
  type        = string
  default     = ""
  sensitive   = true
  validation {
    condition     = var.xero_token_dek_key == "" || can(regex("^[0-9a-fA-F]{64}$", var.xero_token_dek_key))
    error_message = "xero_token_dek_key must be empty or 64 hex characters."
  }
  # Main's api will not start while XERO_CLIENT_ID is set without this key (apps/api/src/env.ts).
  validation {
    condition     = var.xero_client_id == "" || var.xero_token_dek_key != ""
    error_message = "xero_token_dek_key is required while xero_client_id is set (GitHub prod secret XERO_TOKEN_DEK_KEY)."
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

variable "atg_artist_placement" {
  type        = string
  default     = "description"
  description = "Where the artist's name goes on ATG lots: description, title_prefix (title only) or title_and_description."
  validation {
    condition     = contains(["description", "title_prefix", "title_and_description"], var.atg_artist_placement)
    error_message = "atg_artist_placement must be \"description\", \"title_prefix\" or \"title_and_description\"."
  }
}

variable "atg_listing_private" {
  type        = string
  default     = "true"
  description = "When \"true\", auctions are listed Private (White Label only) rather than on the-saleroom marketplace."
  validation {
    condition     = contains(["true", "false"], var.atg_listing_private)
    error_message = "atg_listing_private must be \"true\" or \"false\"."
  }
}

variable "atg_white_label_base_url" {
  type        = string
  default     = ""
  description = "Public White Label origin linked from the admin ATG tab. Empty hides the link."
}

variable "zoho_crm_lead_status_new" {
  type        = string
  default     = "New (Unassigned)"
  description = "Zoho CRM Lead Status picklist value for new website leads."
  validation {
    condition     = trimspace(var.zoho_crm_lead_status_new) != ""
    error_message = "zoho_crm_lead_status_new must not be empty."
  }
}

# --- Production cutover to main: LAX Bid, sign-in service and LAX Account ---------------------
# Used in cutover_settings.tf. Each variable without a default must be set in the GitHub `prod`
# environment (secret or variable of the upper-case name) before any prod plan or apply.


variable "identity_machine_client_secret" {
  type        = string
  sensitive   = true
  description = "Machine client secret shared by api and auth, at least 32 characters (GitHub prod secret IDENTITY_MACHINE_CLIENT_SECRET)."
  validation {
    condition     = length(trimspace(var.identity_machine_client_secret)) >= 32
    error_message = "identity_machine_client_secret must be at least 32 characters (GitHub prod secret IDENTITY_MACHINE_CLIENT_SECRET)."
  }
}

# Machine credentials for Bid admin's staff email change and Data requests, and for "Download my
# data". Each secret is checked by one side and presented by the other; the ids are fixed in
# cutover_settings.tf.
variable "staff_email_change_machine_client_secret" {
  type        = string
  sensitive   = true
  description = "Staff-assisted email change: the api presents it, auth checks it. At least 32 characters (GitHub prod secret STAFF_EMAIL_CHANGE_MACHINE_CLIENT_SECRET)."
  validation {
    condition     = length(trimspace(var.staff_email_change_machine_client_secret)) >= 32
    error_message = "staff_email_change_machine_client_secret must be at least 32 characters (GitHub prod secret STAFF_EMAIL_CHANGE_MACHINE_CLIENT_SECRET)."
  }
}

variable "data_requests_machine_client_secret" {
  type        = string
  sensitive   = true
  description = "Bid admin Data requests: the api presents it, auth checks it. At least 32 characters (GitHub prod secret DATA_REQUESTS_MACHINE_CLIENT_SECRET)."
  validation {
    condition     = length(trimspace(var.data_requests_machine_client_secret)) >= 32
    error_message = "data_requests_machine_client_secret must be at least 32 characters (GitHub prod secret DATA_REQUESTS_MACHINE_CLIENT_SECRET)."
  }
}

variable "subject_export_machine_client_secret" {
  type        = string
  sensitive   = true
  description = "Download my data: the worker presents it to auth's progress and purge routes; auth checks it. At least 32 characters (GitHub prod secret SUBJECT_EXPORT_MACHINE_CLIENT_SECRET)."
  validation {
    condition     = length(trimspace(var.subject_export_machine_client_secret)) >= 32
    error_message = "subject_export_machine_client_secret must be at least 32 characters (GitHub prod secret SUBJECT_EXPORT_MACHINE_CLIENT_SECRET)."
  }
}

variable "subject_export_reader_client_secret" {
  type        = string
  sensitive   = true
  description = "Download my data: the worker presents it to each product's export reader; the api checks it. At least 32 characters (GitHub prod secret IDENTITY_SUBJECT_EXPORT_CLIENT_SECRET)."
  validation {
    condition     = length(trimspace(var.subject_export_reader_client_secret)) >= 32
    error_message = "subject_export_reader_client_secret must be at least 32 characters (GitHub prod secret IDENTITY_SUBJECT_EXPORT_CLIENT_SECRET)."
  }
}

variable "terraform_spaces_access_key_id" {
  type        = string
  sensitive   = true
  description = "Spaces key Terraform uses to manage the private export bucket and its key; never given to an app (GitHub prod secret TF_SPACES_ACCESS_KEY_ID)."
  validation {
    condition     = trimspace(var.terraform_spaces_access_key_id) != ""
    error_message = "terraform_spaces_access_key_id must be set (GitHub prod secret TF_SPACES_ACCESS_KEY_ID)."
  }
}

variable "terraform_spaces_secret_access_key" {
  type        = string
  sensitive   = true
  description = "Secret for terraform_spaces_access_key_id (GitHub prod secret TF_SPACES_SECRET_ACCESS_KEY)."
  validation {
    condition     = trimspace(var.terraform_spaces_secret_access_key) != ""
    error_message = "terraform_spaces_secret_access_key must be set (GitHub prod secret TF_SPACES_SECRET_ACCESS_KEY)."
  }
}

# LAX Account's DSN while sentry/prod has no account project; the same GitHub secret the image
# build bakes in as NEXT_PUBLIC_SENTRY_DSN_ACCOUNT. A project in remote state wins once it exists.
variable "sentry_dsn_account" {
  type        = string
  default     = ""
  sensitive   = true
  description = "SENTRY_DSN_ACCOUNT runtime DSN for LAX Account (GitHub prod secret SENTRY_DSN_ACCOUNT). Empty: account reports no server errors."
}

variable "api_ssr_client_ip_token" {
  type        = string
  sensitive   = true
  description = "Token the Bid web server sends with the visitor address; the same value on api and web, at least 24 characters (GitHub prod secret API_SSR_CLIENT_IP_TOKEN)."
  validation {
    condition     = length(trimspace(var.api_ssr_client_ip_token)) >= 24
    error_message = "api_ssr_client_ip_token must be at least 24 characters (GitHub prod secret API_SSR_CLIENT_IP_TOKEN)."
  }
}

variable "alert_link_secret" {
  type        = string
  sensitive   = true
  description = "Signs confirm and stop links in alert emails; the same value on api and worker, at least 32 characters (GitHub prod secret ALERT_LINK_SECRET)."
  validation {
    condition     = length(trimspace(var.alert_link_secret)) >= 32
    error_message = "alert_link_secret must be at least 32 characters (GitHub prod secret ALERT_LINK_SECRET)."
  }
}

variable "web_revalidate_url" {
  type        = string
  default     = ""
  description = "Full URL of the Bid web cache purge route (POST /api/revalidate) that api and worker call (GitHub prod variable WEB_REVALIDATE_URL). Empty: no purge is sent and public pages refresh when their cache window ends."
  validation {
    condition     = var.web_revalidate_url == "" || can(regex("^https?://[^/]+/api/revalidate$", var.web_revalidate_url))
    error_message = "web_revalidate_url must be empty or the full URL of the web /api/revalidate route (GitHub prod variable WEB_REVALIDATE_URL)."
  }
}

variable "web_revalidate_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Shared secret for the web cache purge route; the same value on api, worker and web, at least 32 characters (GitHub prod secret WEB_REVALIDATE_SECRET). Set together with web_revalidate_url."
  validation {
    condition     = var.web_revalidate_secret == "" || length(trimspace(var.web_revalidate_secret)) >= 32
    error_message = "web_revalidate_secret must be empty or at least 32 characters (GitHub prod secret WEB_REVALIDATE_SECRET)."
  }
  validation {
    condition     = (var.web_revalidate_secret == "") == (var.web_revalidate_url == "")
    error_message = "Set web_revalidate_url and web_revalidate_secret together, or neither."
  }
}

variable "oidc_client_secret_lax_bid_web" {
  type        = string
  sensitive   = true
  description = "Client secret of the lax-bid-web sign-in client; the same value is registered by configure-oidc-clients (GitHub prod secret OIDC_CLIENT_SECRET_LAX_BID_WEB)."
  validation {
    condition     = length(trimspace(var.oidc_client_secret_lax_bid_web)) >= 32
    error_message = "oidc_client_secret_lax_bid_web must be at least 32 characters (GitHub prod secret OIDC_CLIENT_SECRET_LAX_BID_WEB)."
  }
}

variable "oidc_client_secret_lax_account_web" {
  type        = string
  sensitive   = true
  description = "Client secret of the lax-account-web sign-in client; the same value is registered by configure-oidc-clients (GitHub prod secret OIDC_CLIENT_SECRET_LAX_ACCOUNT_WEB)."
  validation {
    condition     = length(trimspace(var.oidc_client_secret_lax_account_web)) >= 32
    error_message = "oidc_client_secret_lax_account_web must be at least 32 characters (GitHub prod secret OIDC_CLIENT_SECRET_LAX_ACCOUNT_WEB)."
  }
}

variable "bid_bff_session_encryption_key" {
  type        = string
  sensitive   = true
  description = "Bid web session key: 32 bytes as 64 hex characters, e.g. openssl rand -hex 32 (GitHub prod secret BID_BFF_SESSION_ENCRYPTION_KEY)."
  validation {
    condition     = can(regex("^[0-9a-fA-F]{64}$", var.bid_bff_session_encryption_key))
    error_message = "bid_bff_session_encryption_key must be 64 hex characters (GitHub prod secret BID_BFF_SESSION_ENCRYPTION_KEY)."
  }
}

variable "lax_account_session_encryption_key" {
  type        = string
  sensitive   = true
  description = "LAX Account session key, at least 32 characters, e.g. openssl rand -hex 32 (GitHub prod secret LAX_ACCOUNT_SESSION_ENCRYPTION_KEY)."
  validation {
    condition     = length(trimspace(var.lax_account_session_encryption_key)) >= 32
    error_message = "lax_account_session_encryption_key must be at least 32 characters (GitHub prod secret LAX_ACCOUNT_SESSION_ENCRYPTION_KEY)."
  }
}

# Proxy ranges. Each must be the address range the platform ingress (and, for the API, the Bid web
# server) connects from, proven on test before it is set here. Cloudflare's ranges alone pass the
# start-up check but put every visitor in one rate-limit bucket.
variable "auth_trusted_proxy_cidrs" {
  type        = string
  description = "Comma-separated CIDRs whose forwarded client address the sign-in service believes (GitHub prod variable AUTH_TRUSTED_PROXY_CIDRS)."
  validation {
    condition     = trimspace(var.auth_trusted_proxy_cidrs) != ""
    error_message = "auth_trusted_proxy_cidrs must be set (GitHub prod variable AUTH_TRUSTED_PROXY_CIDRS); auth will not start without it."
  }
}

variable "api_trusted_proxy_cidrs" {
  type        = string
  description = "Comma-separated CIDRs whose forwarded client address and client-IP token the API believes; must contain the address the Bid web server's calls arrive from (GitHub prod variable API_TRUSTED_PROXY_CIDRS)."
  validation {
    condition     = trimspace(var.api_trusted_proxy_cidrs) != ""
    error_message = "api_trusted_proxy_cidrs must be set (GitHub prod variable API_TRUSTED_PROXY_CIDRS)."
  }
}

variable "web_trusted_proxy_cidrs" {
  type        = string
  description = "Comma-separated CIDRs the Bid web server trusts for the visitor address (GitHub prod variable WEB_TRUSTED_PROXY_CIDRS)."
  validation {
    condition     = trimspace(var.web_trusted_proxy_cidrs) != ""
    error_message = "web_trusted_proxy_cidrs must be set (GitHub prod variable WEB_TRUSTED_PROXY_CIDRS)."
  }
}

variable "account_trusted_proxy_cidrs" {
  type        = string
  description = "Comma-separated CIDRs LAX Account trusts for the visitor address (GitHub prod variable ACCOUNT_TRUSTED_PROXY_CIDRS)."
  validation {
    condition     = trimspace(var.account_trusted_proxy_cidrs) != ""
    error_message = "account_trusted_proxy_cidrs must be set (GitHub prod variable ACCOUNT_TRUSTED_PROXY_CIDRS)."
  }
}

variable "web_instance_count" {
  type        = number
  default     = 2
  description = "Bid web instances (GitHub prod variable WEB_INSTANCE_COUNT). 2 is today's live count for the release build. Set to 1 in window step W7: main's public page cache is per instance and a purge reaches only one, until the purge fan-out lands."
  validation {
    condition     = var.web_instance_count >= 1 && floor(var.web_instance_count) == var.web_instance_count
    error_message = "web_instance_count must be a whole number of at least 1 (GitHub prod variable WEB_INSTANCE_COUNT)."
  }
}

variable "account_enabled" {
  type        = bool
  default     = false
  description = "Adds the LAX Account component and the account.lax.bid route. Leave false until the lax-prod-account image for the deploy SHA exists in DOCR (main's image build); release has no account image."
}

variable "account_image_tag" {
  type        = string
  default     = ""
  description = "Immutable DOCR SHA for LAX Account. Empty inherits app_image_tag."
}



# Rollout flags the live spec already sets on api and web; main treats unset as off in production.
variable "strict_bid_eligibility_enabled" {
  type        = string
  description = "STRICT_BID_ELIGIBILITY_ENABLED on api and web (GitHub prod variable of the same name)."
  validation {
    condition     = contains(["true", "false"], var.strict_bid_eligibility_enabled)
    error_message = "strict_bid_eligibility_enabled must be \"true\" or \"false\"."
  }
}

variable "kyc_onboarding_enabled" {
  type        = string
  description = "KYC_ONBOARDING_ENABLED on web (GitHub prod variable of the same name)."
  validation {
    condition     = contains(["true", "false"], var.kyc_onboarding_enabled)
    error_message = "kyc_onboarding_enabled must be \"true\" or \"false\"."
  }
}

variable "full_buyer_onboarding_enabled" {
  type        = string
  description = "FULL_BUYER_ONBOARDING_ENABLED on web (GitHub prod variable of the same name)."
  validation {
    condition     = contains(["true", "false"], var.full_buyer_onboarding_enabled)
    error_message = "full_buyer_onboarding_enabled must be \"true\" or \"false\"."
  }
}

variable "marketing_prompts_enabled" {
  type        = string
  description = "MARKETING_PROMPTS_ENABLED on web (GitHub prod variable of the same name)."
  validation {
    condition     = contains(["true", "false"], var.marketing_prompts_enabled)
    error_message = "marketing_prompts_enabled must be \"true\" or \"false\"."
  }
}

variable "production_migration_through" {
  type        = string
  default     = ""
  description = "Migration ceiling for main's migrate job (GitHub prod variable PRODUCTION_MIGRATION_THROUGH). Empty leaves it unset; \"head\" is for the cutover window only."
  validation {
    condition     = contains(["", "0159", "0160", "0161", "head"], trimspace(var.production_migration_through))
    error_message = "production_migration_through must be empty, 0159, 0160, 0161 or head."
  }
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
