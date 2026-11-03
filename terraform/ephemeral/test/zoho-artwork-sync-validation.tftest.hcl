# Static contract: Zoho artwork sync settings are validated, default off, and wired on test.
run "zoho_artwork_sync_wiring" {
  assert {
    condition     = can(regex("contains\\(\\[\"off\", \"dry_run\", \"live\"\\], var\\.zoho_artwork_sync_mode\\)", file("${path.module}/variables.tf")))
    error_message = "zoho_artwork_sync_mode must validate off, dry_run, and live"
  }

  assert {
    condition     = can(regex("zoho_artwork_sync_mode\\s+= local\\.zoho_crm_oauth_configured \\? var\\.zoho_artwork_sync_mode : \"off\"", file("${path.module}/main.tf")))
    error_message = "the artwork sync must fall back to off without Zoho OAuth"
  }

  assert {
    condition     = can(regex("ZOHO_ARTWORK_WEBHOOK_SECRET", file("${path.module}/main.tf")))
    error_message = "main.tf must pass ZOHO_ARTWORK_WEBHOOK_SECRET to the API"
  }
}
