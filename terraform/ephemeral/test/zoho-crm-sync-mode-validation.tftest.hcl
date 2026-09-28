# Static contract: test Zoho CRM sync mode is validated and wired from variables.
run "zoho_crm_sync_mode_validation_present" {
  assert {
    condition = can(regex(
      "variable \"zoho_crm_sync_mode\"",
      file("${path.module}/variables.tf"),
    ))
    error_message = "variables.tf must declare zoho_crm_sync_mode"
  }

  assert {
    condition = can(regex(
      "contains\\(\\[\"off\", \"dry_run\", \"canary\", \"live\"\\]",
      file("${path.module}/variables.tf"),
    ))
    error_message = "zoho_crm_sync_mode must validate off, dry_run, canary, and live"
  }

  assert {
    condition = can(regex(
      "var\\.zoho_crm_sync_mode",
      file("${path.module}/main.tf"),
    ))
    error_message = "main.tf must use var.zoho_crm_sync_mode for the test worker"
  }
}
