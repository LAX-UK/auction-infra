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
      nonsensitive(one([for binding in cloudflare_workers_script.maintenance[0].secret_text_binding : binding.text if binding.name == "ALLOWED_IPS"]) == "198.51.100.7,2001:db8::/48") &&
      length([for binding in cloudflare_workers_script.maintenance[0].plain_text_binding : binding if binding.name == "ALLOWED_IPS"]) == 0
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

run "back_by_reaches_the_worker" {
  command = plan

  variables {
    enabled     = true
    allowed_ips = ["198.51.100.7"]
    back_by     = "07:00"
  }

  assert {
    condition     = one([for binding in cloudflare_workers_script.maintenance[0].plain_text_binding : binding.text if binding.name == "BACK_BY"]) == "07:00"
    error_message = "the Worker must receive the return time"
  }
}

run "malformed_back_by_is_refused" {
  command = plan

  variables {
    back_by = "soon"
  }

  expect_failures = [var.back_by]
}

run "auctions_host_is_refused" {
  command = plan

  variables {
    hosts = ["lax.bid", "auctions.lax.bid"]
  }

  expect_failures = [var.hosts]
}
