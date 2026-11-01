# Contract: maintenance is off by default and, when on, covers every listed host and keeps staff access.
# Run with: cd terraform/modules/maintenance-page && terraform init -backend=false && terraform test

mock_provider "cloudflare" {}

variables {
  account_id = "account"
  zone_id    = "zone"
  hosts      = ["lax.bid", "api.lax.bid", "auth.lax.bid", "ws.lax.bid", "account.lax.bid"]
}

run "off_by_default" {
  command = plan

  assert {
    condition     = length(cloudflare_workers_script.maintenance) == 0 && length(cloudflare_workers_route.maintenance) == 0
    error_message = "nothing may be created while maintenance is off"
  }
}

run "on_covers_every_host" {
  command = plan

  variables {
    enabled     = true
    allowed_ips = ["198.51.100.7", "2001:db8::/48"]
  }

  assert {
    condition     = toset([for route in cloudflare_workers_route.maintenance : route.pattern]) == toset(["lax.bid/*", "api.lax.bid/*", "auth.lax.bid/*", "ws.lax.bid/*", "account.lax.bid/*"])
    error_message = "every host must route through the maintenance Worker on every path"
  }

  assert {
    condition = (
      cloudflare_workers_script.maintenance[0].module == true &&
      strcontains(cloudflare_workers_script.maintenance[0].content, "ALLOWED_IPS") &&
      one(cloudflare_workers_script.maintenance[0].plain_text_binding).text == "198.51.100.7,2001:db8::/48"
    )
    error_message = "the Worker must receive the staff allow-list"
  }
}

run "on_without_allow_list_is_refused" {
  command = plan

  variables {
    enabled = true
  }

  expect_failures = [cloudflare_workers_script.maintenance]
}
