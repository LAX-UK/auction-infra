# Contract: the standing rule is the app only; bootstrap addresses are validated /32 hosts.
# Run with: cd terraform/modules/database-trusted-sources && terraform init -backend=false && terraform test

mock_provider "digitalocean" {}

variables {
  cluster_id = "11111111-1111-1111-1111-111111111111"
  app_id     = "d8f9fadc-e218-4ab7-a30b-021ce9a36930"
}

run "off_by_default_creates_nothing" {
  command = plan

  assert {
    condition     = length(digitalocean_database_firewall.this) == 0 && length(terraform_data.app_id) == 0
    error_message = "nothing may be created while the module is off"
  }
}

run "standing_rule_is_exactly_the_app" {
  command = plan

  variables {
    enabled = true
  }

  assert {
    condition = (
      length(digitalocean_database_firewall.this[0].rule) == 1 &&
      one([for r in digitalocean_database_firewall.this[0].rule : r.type]) == "app" &&
      one([for r in digitalocean_database_firewall.this[0].rule : r.value]) == "d8f9fadc-e218-4ab7-a30b-021ce9a36930"
    )
    error_message = "the only standing rule must be the environment app"
  }

  assert {
    condition     = digitalocean_database_firewall.this[0].cluster_id == "11111111-1111-1111-1111-111111111111"
    error_message = "the firewall must protect the given cluster"
  }
}

run "bootstrap_address_is_added_at_creation" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["198.51.100.7", "203.0.113.9/32"]
  }

  assert {
    condition = (
      length(digitalocean_database_firewall.this) == 1 &&
      output.rules == [
        { type = "app", value = "d8f9fadc-e218-4ab7-a30b-021ce9a36930" },
        { type = "ip_addr", value = "198.51.100.7" },
        { type = "ip_addr", value = "203.0.113.9/32" },
      ]
    )
    error_message = "the app rule plus the bootstrap addresses must be rendered"
  }
}

run "replace_trigger_carries_the_app_id" {
  command = plan

  variables {
    enabled = true
  }

  # ignore_changes and replace_triggered_by are lifecycle settings that a plan test cannot observe;
  # CI also greps main.tf for both (terraform-test.yml). Here: the replace trigger carries the app id.
  assert {
    condition     = terraform_data.app_id[0].input == "d8f9fadc-e218-4ab7-a30b-021ce9a36930"
    error_message = "the replace trigger must carry the app id"
  }
}

run "empty_app_id_is_refused" {
  command = plan

  variables {
    enabled = true
    app_id  = ""
  }

  expect_failures = [var.app_id]
}

run "open_to_the_world_is_refused" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["0.0.0.0/0"]
  }

  expect_failures = [var.bootstrap_trusted_ips]
}

run "wide_range_is_refused" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["198.51.100.0/24"]
  }

  expect_failures = [var.bootstrap_trusted_ips]
}

run "non_address_is_refused" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["not-an-ip"]
  }

  expect_failures = [var.bootstrap_trusted_ips]
}

run "loopback_is_refused" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["127.0.0.1"]
  }

  expect_failures = [var.bootstrap_trusted_ips]
}

run "private_10_is_refused" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["10.1.2.3"]
  }

  expect_failures = [var.bootstrap_trusted_ips]
}

run "private_172_is_refused" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["172.20.0.5"]
  }

  expect_failures = [var.bootstrap_trusted_ips]
}

run "private_192_is_refused" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["192.168.1.10"]
  }

  expect_failures = [var.bootstrap_trusted_ips]
}

run "link_local_is_refused" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["169.254.169.254"]
  }

  expect_failures = [var.bootstrap_trusted_ips]
}

run "broadcast_is_refused" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["255.255.255.255"]
  }

  expect_failures = [var.bootstrap_trusted_ips]
}

run "public_address_just_outside_private_ranges_is_accepted" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["172.32.0.1", "11.0.0.1", "192.169.0.1"]
  }

  assert {
    condition     = length(output.rules) == 4
    error_message = "public addresses next to private ranges must be accepted"
  }
}

run "bootstrap_addresses_stay_out_of_plan_text" {
  command = plan

  variables {
    enabled               = true
    bootstrap_trusted_ips = ["198.51.100.7"]
  }

  assert {
    condition     = issensitive(var.bootstrap_trusted_ips) && issensitive(output.rules) && issensitive(output.bootstrap_rules)
    error_message = "the runner address must be marked sensitive in the variable and in every output that carries it"
  }
}
