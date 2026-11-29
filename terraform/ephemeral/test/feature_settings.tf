# Feature settings for the test environment: alert emails, "Download my data", staff email change,
# data requests, moving originals between lax.art and LAX Bid, and the per-product mail sender.
# Each machine-client pair is generated here and given to both ends, so the two sides always agree.
# The pairs are checked by the apps from their environment (apps/auth and apps/api); nothing needs
# registering in the database.

# --- Alert emails ---------------------------------------------------------------------------
# Signs confirm and stop links. The Bid API and the worker share one secret. shop-api has its own.
resource "random_password" "alert_link_secret" {
  length  = 48
  special = false
}

resource "random_password" "shop_alert_link_secret" {
  length  = 48
  special = false
}

# --- Visitor address from the web server -----------------------------------------------------
# The Bid web server tells the Bid API the visitor's address (rate limits, audit records) with this
# shared token; without it the API keys on the web server's own address.
resource "random_password" "ssr_client_ip_token" {
  length  = 48
  special = false
}

# --- Client address diagnostic (temporary) ---------------------------------------------------
# Switches on the auth and api diagnostic route that reports which address ranges requests arrive
# from, so the production trusted proxy ranges can be set from evidence. The apps refuse it outside
# APP_ENV=test. Remove with the diagnostic in the monorepo.
resource "random_password" "client_address_diagnostic_token" {
  length  = 48
  special = false
}

# --- Machine clients (client id differs per purpose; the secret is at least 32 characters) -----
# Staff-assisted email change: auth checks it, the Bid API presents it.
resource "random_password" "staff_email_change_secret" {
  length  = 48
  special = false
}

# Staff "Data requests": auth checks it, the Bid API presents it.
resource "random_password" "data_requests_secret" {
  length  = 48
  special = false
}

# "Download my data", worker to Identity: auth checks it, the worker presents it.
resource "random_password" "subject_export_worker_secret" {
  length  = 48
  special = false
}

# "Download my data", worker to Bid and shop-api: they check it, the worker presents it.
resource "random_password" "subject_export_reader_secret" {
  length  = 48
  special = false
}

# Moving originals between lax.art and LAX Bid: the same pair on the Bid API and shop-api.
resource "random_password" "inventory_move_secret" {
  length  = 48
  special = false
}

# --- Private bucket for "Download my data" copies -------------------------------------------
# Holds personal data and nothing else, so it has its own bucket and its own keys; the media
# bucket's keys are never reused. Objects expire after 8 days, behind the application's 7-day
# download window.
resource "digitalocean_spaces_bucket" "subject_exports" {
  name          = local.subject_export_bucket
  region        = local.region
  acl           = "private"
  force_destroy = true

  lifecycle_rule {
    id      = "expire-personal-exports"
    enabled = true
    prefix  = "subject-exports/"

    expiration {
      days = 8
    }

    abort_incomplete_multipart_upload_days = 1
  }
}

# The worker writes and deletes (readwrite covers delete).
resource "digitalocean_spaces_key" "subject_export_write" {
  name = "lax-test-subject-export-write"

  grant {
    bucket     = digitalocean_spaces_bucket.subject_exports.name
    permission = "readwrite"
  }
}

# Identity only signs short-lived downloads, so it reads.
resource "digitalocean_spaces_key" "subject_export_read" {
  name = "lax-test-subject-export-read"

  grant {
    bucket     = digitalocean_spaces_bucket.subject_exports.name
    permission = "read"
  }
}

locals {
  subject_export_bucket   = "lax-test-subject-exports"
  subject_export_endpoint = "https://${local.region}.digitaloceanspaces.com"

  # Machine client ids. They must differ from each other and from IDENTITY_MACHINE_CLIENT_ID.
  staff_email_change_client_id = "staff-email-change"
  data_requests_client_id      = "bid-data-requests"
  subject_export_worker_id     = "subject-export-worker"
  subject_export_reader_id     = "subject-export"
  inventory_move_client_id     = "inventory-move"

  # Neither Postmark sender domain for lax.art or LAX Shop is verified on test. Both products send
  # from the verified test domain under their own display name. Bid (London Auction Xchange LTD)
  # sends as "London Auction Xchange", the same name as EMAIL_FROM.
  default_email_from_by_product = {
    bid  = "London Auction Xchange <no-reply@mail.test.lax.bid>"
    shop = "LAX Shop <no-reply@mail.test.lax.bid>"
    art  = "lax.art <no-reply@mail.test.lax.bid>"
  }
  email_from_by_product = trimspace(var.email_from_by_product) != "" ? var.email_from_by_product : jsonencode(local.default_email_from_by_product)

  # Bid and Shop reach each other and Identity by the addresses their neighbours already use.
  bid_api_internal_url  = local.api_public_url
  shop_api_internal_url = "http://shop-api:3011"
  identity_internal_url = local.oidc_issuer_url

  # Environment added to each component.
  feature_env = {
    web = [
      { key = "API_SSR_CLIENT_IP_TOKEN", value = random_password.ssr_client_ip_token.result, type = "SECRET", scope = "RUN_TIME" },
    ]
    api = [
      { key = "CLIENT_ADDRESS_DIAGNOSTIC_TOKEN", value = random_password.client_address_diagnostic_token.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "API_SSR_CLIENT_IP_TOKEN", value = random_password.ssr_client_ip_token.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "ALERT_LINK_SECRET", value = random_password.alert_link_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "IDENTITY_STAFF_EMAIL_CHANGE_CLIENT_ID", value = local.staff_email_change_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_STAFF_EMAIL_CHANGE_CLIENT_SECRET", value = random_password.staff_email_change_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "IDENTITY_DATA_REQUESTS_CLIENT_ID", value = local.data_requests_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_DATA_REQUESTS_CLIENT_SECRET", value = random_password.data_requests_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_ID", value = local.subject_export_reader_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_SECRET", value = random_password.subject_export_reader_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "INVENTORY_MACHINE_CLIENT_ID", value = local.inventory_move_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "INVENTORY_MACHINE_CLIENT_SECRET", value = random_password.inventory_move_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "SHOP_API_INTERNAL_URL", value = local.shop_api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
    ]

    auth = [
      { key = "CLIENT_ADDRESS_DIAGNOSTIC_TOKEN", value = random_password.client_address_diagnostic_token.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "STAFF_EMAIL_CHANGE_MACHINE_CLIENT_ID", value = local.staff_email_change_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "STAFF_EMAIL_CHANGE_MACHINE_CLIENT_SECRET", value = random_password.staff_email_change_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "DATA_REQUESTS_MACHINE_CLIENT_ID", value = local.data_requests_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "DATA_REQUESTS_MACHINE_CLIENT_SECRET", value = random_password.data_requests_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_MACHINE_CLIENT_ID", value = local.subject_export_worker_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_MACHINE_CLIENT_SECRET", value = random_password.subject_export_worker_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_BUCKET", value = digitalocean_spaces_bucket.subject_exports.name, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_REGION", value = local.region, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_ENDPOINT", value = local.subject_export_endpoint, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_READ_ACCESS_KEY_ID", value = digitalocean_spaces_key.subject_export_read.access_key, type = "SECRET", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_READ_SECRET_ACCESS_KEY", value = digitalocean_spaces_key.subject_export_read.secret_key, type = "SECRET", scope = "RUN_TIME" },
    ]

    shop_api = [
      { key = "ALERTS_SEND_MODE", value = var.alerts_send_mode, type = "GENERAL", scope = "RUN_TIME" },
      { key = "ALERT_LINK_SECRET", value = random_password.shop_alert_link_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_ID", value = local.subject_export_reader_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_SECRET", value = random_password.subject_export_reader_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "INVENTORY_MACHINE_CLIENT_ID", value = local.inventory_move_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "INVENTORY_MACHINE_CLIENT_SECRET", value = random_password.inventory_move_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "BID_API_INTERNAL_URL", value = local.bid_api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
    ]

    worker = [
      { key = "ALERTS_SEND_MODE", value = var.alerts_send_mode, type = "GENERAL", scope = "RUN_TIME" },
      { key = "ALERT_LINK_SECRET", value = random_password.alert_link_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "EMAIL_FROM_BY_PRODUCT", value = local.email_from_by_product, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_INTERNAL_BASE_URL", value = local.identity_internal_url, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SHOP_API_INTERNAL_BASE_URL", value = local.shop_api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
      # Zoho listing sync and QC-ready read lax.art through shop-api's inventory machine routes,
      # with the same pair shop-api and the Bid API already hold.
      { key = "SHOP_API_INVENTORY_BASE_URL", value = local.shop_api_internal_url, type = "GENERAL", scope = "RUN_TIME" },
      { key = "INVENTORY_MACHINE_CLIENT_ID", value = local.inventory_move_client_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "INVENTORY_MACHINE_CLIENT_SECRET", value = random_password.inventory_move_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_MACHINE_CLIENT_ID", value = local.subject_export_worker_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_MACHINE_CLIENT_SECRET", value = random_password.subject_export_worker_secret.result, type = "SECRET", scope = "RUN_TIME" },
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_ID", value = local.subject_export_reader_id, type = "GENERAL", scope = "RUN_TIME" },
      { key = "IDENTITY_SUBJECT_EXPORT_CLIENT_SECRET", value = random_password.subject_export_reader_secret.result, type = "SECRET", scope = "RUN_TIME" },
      # Products each "Download my data" copy covers besides LAX Account; required outside
      # APP_ENV=development. Test runs shop-api, so both (needs SHOP_API_INTERNAL_BASE_URL above).
      { key = "SUBJECT_EXPORT_PRODUCTS", value = "bid,shop", type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_BUCKET", value = digitalocean_spaces_bucket.subject_exports.name, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_REGION", value = local.region, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_ENDPOINT", value = local.subject_export_endpoint, type = "GENERAL", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_WRITE_ACCESS_KEY_ID", value = digitalocean_spaces_key.subject_export_write.access_key, type = "SECRET", scope = "RUN_TIME" },
      { key = "SUBJECT_EXPORT_WRITE_SECRET_ACCESS_KEY", value = digitalocean_spaces_key.subject_export_write.secret_key, type = "SECRET", scope = "RUN_TIME" },
    ]
  }
}
