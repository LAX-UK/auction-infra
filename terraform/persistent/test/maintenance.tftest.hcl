# Contract: test maintenance is off by default and, when on, covers exactly the five test hosts.
# Run with: cd terraform/persistent/test && terraform init -backend=false && terraform test

mock_provider "cloudflare" {}
mock_provider "digitalocean" {}

variables {
  digitalocean_token    = "token"
  cloudflare_api_token  = "token"
  cloudflare_account_id = "account"
}

run "off_by_default" {
  command = plan

  assert {
    condition     = length(module.maintenance.routed_hosts) == 0
    error_message = "no host may be behind the maintenance page unless maintenance_enabled is set"
  }
}

run "on_covers_the_test_hosts_only" {
  command = plan

  variables {
    maintenance_enabled     = true
    maintenance_allowed_ips = ["198.51.100.7"]
    maintenance_back_by     = "07:00"
  }

  assert {
    condition = toset(module.maintenance.routed_hosts) == toset([
      "test.lax.bid", "test-api.lax.bid", "test-auth.lax.bid", "test-ws.lax.bid", "test-account.lax.bid",
    ])
    error_message = "maintenance must cover the test web, api, auth, ws and account hosts"
  }

  assert {
    condition     = !contains(module.maintenance.routed_hosts, "auctions.lax.bid") && !contains(module.maintenance.routed_hosts, "lax.bid")
    error_message = "neither the ATG white-label host nor the prod apex may be covered by the test page"
  }
}
