terraform {
  required_version = "= 1.9.8"

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "= 4.45.0"
    }
  }
}

# Planned-maintenance switch for the production hosts. When enabled, a Worker in front of each
# host returns a branded 503 to everyone outside the staff allow-list (workers/maintenance-page).
# Off by default: nothing is created until `enabled` is true.

resource "cloudflare_workers_script" "maintenance" {
  count = var.enabled ? 1 : 0

  account_id         = var.account_id
  name               = var.worker_name
  content            = file("${path.module}/../../../workers/maintenance-page/maintenance.js")
  module             = true
  compatibility_date = "2025-09-01"

  # A Worker secret, so the staff addresses never appear in plans, state diffs or logs.
  secret_text_binding {
    name = "ALLOWED_IPS"
    text = join(",", var.allowed_ips)
  }

  plain_text_binding {
    name = "BACK_BY"
    text = var.back_by
  }

  lifecycle {
    precondition {
      condition     = length(var.allowed_ips) > 0
      error_message = "Set at least one staff address in allowed_ips before enabling maintenance, or staff cannot smoke-test behind it."
    }
  }
}

resource "cloudflare_workers_route" "maintenance" {
  for_each = var.enabled ? toset(var.hosts) : toset([])

  zone_id     = var.zone_id
  pattern     = "${each.value}/*"
  script_name = cloudflare_workers_script.maintenance[0].name
}
