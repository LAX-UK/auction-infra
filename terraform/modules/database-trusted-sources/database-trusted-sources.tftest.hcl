# Contract: the standing rule is the app (or, when standing_ips is set, one ip_addr rule per egress
# address instead); bootstrap addresses are validated /32 hosts.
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

run "empty_standing_ips_keeps_the_app_rule" {
  command = plan

  variables {
    enabled      = true
    standing_ips = []
  }

  assert {
    condition     = jsonencode(output.standing_rules) == jsonencode([{ type = "app", value = "d8f9fadc-e218-4ab7-a30b-021ce9a36930" }])
    error_message = "with no standing_ips the standing rule must be the app rule, as before"
  }

  assert {
    condition     = terraform_data.app_id[0].input == "d8f9fadc-e218-4ab7-a30b-021ce9a36930"
    error_message = "with no standing_ips the replace trigger must carry the app id, as before"
  }
}

run "standing_ips_replace_the_app_rule" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.5", "10.114.0.6/32"]
  }

  assert {
    condition = jsonencode(output.standing_rules) == jsonencode([
      { type = "ip_addr", value = "10.114.0.5" },
      { type = "ip_addr", value = "10.114.0.6/32" },
    ])
    error_message = "standing_ips must be rendered as ip_addr rules, one per address"
  }

  assert {
    condition     = length([for r in output.standing_rules : r if r.type == "app"]) == 0
    error_message = "the app rule must not be present while standing_ips is set"
  }

  assert {
    condition     = length(digitalocean_database_firewall.this) == 1 && length(output.rules) == 2
    error_message = "the firewall must carry exactly the address rules"
  }
}

run "standing_ips_come_before_bootstrap_addresses" {
  command = plan

  variables {
    enabled               = true
    standing_ips          = ["10.114.0.5"]
    bootstrap_trusted_ips = ["198.51.100.7"]
  }

  assert {
    condition = output.rules == [
      { type = "ip_addr", value = "10.114.0.5" },
      { type = "ip_addr", value = "198.51.100.7" },
    ]
    error_message = "standing address rules must come first, then the bootstrap addresses"
  }
}

run "replace_trigger_follows_standing_ips" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.6", "10.114.0.5"]
  }

  assert {
    condition     = terraform_data.app_id[0].input == sha256("10.114.0.5,10.114.0.6")
    error_message = "the replace trigger must be the hash of the sorted standing addresses so a changed list replaces the firewall"
  }

  assert {
    condition     = terraform_data.app_id[0].input != "d8f9fadc-e218-4ab7-a30b-021ce9a36930"
    error_message = "the app id must not be the trigger while standing_ips is set"
  }
}

run "replace_trigger_ignores_the_32_suffix_and_order" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.6/32", "10.114.0.5"]
  }

  assert {
    condition     = terraform_data.app_id[0].input == sha256("10.114.0.5,10.114.0.6")
    error_message = "x and x/32 are the same address: the trigger must hash the normalised, sorted list"
  }
}

run "summary_output_holds_no_address" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.5", "10.114.0.6"]
  }

  assert {
    condition     = jsonencode(output.standing_rule_summary) == jsonencode([{ type = "ip_addr", value = "standing address #1" }, { type = "ip_addr", value = "standing address #2" }])
    error_message = "the summary must name addresses by position only"
  }
}

run "summary_output_in_app_mode_is_the_app_rule" {
  command = plan

  assert {
    condition     = jsonencode(output.standing_rule_summary) == jsonencode([{ type = "app", value = "d8f9fadc-e218-4ab7-a30b-021ce9a36930" }])
    error_message = "with no standing_ips the summary must equal the app rule, as the stack output did before"
  }
}

run "standing_ips_off_creates_nothing" {
  command = plan

  variables {
    standing_ips = ["10.114.0.5"]
  }

  assert {
    condition     = length(digitalocean_database_firewall.this) == 0 && length(terraform_data.app_id) == 0
    error_message = "nothing may be created while the module is off, whatever standing_ips holds"
  }
}

run "five_standing_ips_are_accepted" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.1", "10.114.0.2", "10.114.0.3", "10.114.0.4", "10.114.0.5"]
  }

  assert {
    condition     = length(output.standing_rules) == 5
    error_message = "five addresses are the limit and must be accepted"
  }
}

run "six_standing_ips_are_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.1", "10.114.0.2", "10.114.0.3", "10.114.0.4", "10.114.0.5", "10.114.0.6"]
  }

  expect_failures = [var.standing_ips]
}

run "duplicate_standing_ips_are_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.5", "10.114.0.5"]
  }

  expect_failures = [var.standing_ips]
}

run "duplicate_standing_ips_with_32_suffix_are_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.5", "10.114.0.5/32"]
  }

  expect_failures = [var.standing_ips]
}

run "standing_ip_range_is_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.0/24"]
  }

  expect_failures = [var.standing_ips]
}

run "standing_ip_all_addresses_range_is_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["0.0.0.0/0"]
  }

  expect_failures = [var.standing_ips]
}

run "standing_ip_non_address_is_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["not-an-ip"]
  }

  expect_failures = [var.standing_ips]
}

run "standing_ip_loopback_is_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["127.0.0.1"]
  }

  expect_failures = [var.standing_ips]
}

run "standing_ips_allow_every_private_range" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["10.114.0.5", "172.20.0.5", "192.168.1.10"]
  }

  assert {
    condition     = length(output.standing_rules) == 3
    error_message = "private VPC ranges must be accepted for standing_ips"
  }
}

run "standing_ip_public_address_is_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["198.51.100.7"]
  }

  expect_failures = [var.standing_ips]
}

run "standing_ip_just_outside_172_16_is_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["172.32.0.5"]
  }

  expect_failures = [var.standing_ips]
}

run "standing_ip_shared_address_space_is_refused" {
  command = plan

  variables {
    enabled      = true
    standing_ips = ["100.64.0.5"]
  }

  expect_failures = [var.standing_ips]
}
