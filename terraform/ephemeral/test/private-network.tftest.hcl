# Static contract for the optional private network (VPC) switch on the test app.
# Off by default; when on, only the app's own runtime connections use private hosts.
# Run with: cd terraform/ephemeral/test && terraform test -filter=private-network.tftest.hcl

run "switch_is_off_by_default" {
  module {
    source = "../../modules/stack-source"
  }

  variables {
    stack_dir = "."
  }

  assert {
    condition     = can(regex("variable \"app_private_network\" \\{[^}]*default\\s*=\\s*false", output.variables_tf))
    error_message = "app_private_network must default to false so merging changes nothing"
  }

  assert {
    condition     = can(regex("app_vpc_id\\s*=\\s*var\\.app_private_network \\? module\\.postgres\\.private_network_uuid : null", output.main_tf))
    error_message = "vpc_id must be the Postgres cluster VPC when on and null when off"
  }
}

run "app_connections_use_the_single_host_choice" {
  module {
    source = "../../modules/stack-source"
  }

  variables {
    stack_dir = "."
  }

  assert {
    condition     = can(regex("app_db_host\\s*=\\s*var\\.app_private_network \\? module\\.postgres\\.private_host : module\\.postgres\\.host", output.main_tf))
    error_message = "app_db_host must switch between private_host and host on app_private_network"
  }

  assert {
    condition     = length(regexall("value = module\\.redis\\.uri", output.main_tf)) == 0 && length(regexall("value = local\\.database_url_", output.main_tf)) == 0 && length(regexall("value = module\\.postgres\\.owner_uri", output.main_tf)) == 0
    error_message = "components must use the app_* locals, not the public URIs directly"
  }
}

run "operator_paths_stay_public" {
  module {
    source = "../../modules/stack-source"
  }

  variables {
    stack_dir = "."
  }

  assert {
    condition     = can(regex("host\\s*=\\s*module\\.postgres\\.host", output.main_tf))
    error_message = "the postgresql provider runs on GitHub runners and must keep the public host"
  }

  assert {
    condition     = can(regex("output \"database_url_auth\" \\{\\s*value\\s*=\\s*local\\.database_url_auth", output.outputs_tf)) && can(regex("output \"database_url_api\" \\{\\s*value\\s*=\\s*local\\.database_url_api", output.outputs_tf)) && can(regex("output \"database_url_shop\" \\{\\s*value\\s*=\\s*local\\.database_url_shop", output.outputs_tf)) && can(regex("output \"database_url_worker\" \\{\\s*value\\s*=\\s*local\\.database_url_worker", output.outputs_tf))
    error_message = "the auth, api, shop and worker database_url outputs used by CI must keep the public URLs"
  }

  assert {
    condition     = can(regex("module \"postgres_rbac\" \\{[^}]*database_url_owner\\s*=\\s*module\\.postgres\\.owner_uri\\s", output.main_tf))
    error_message = "module postgres_rbac runs on GitHub runners and must use module.postgres.owner_uri (the public URI)"
  }

  assert {
    condition     = can(regex("output \"redis_uri\" \\{[^}]*module\\.redis\\.uri", output.outputs_tf)) && !can(regex("private_(host|uri)", output.outputs_tf))
    error_message = "stack outputs used by CI must keep public hosts"
  }
}

run "database_firewalls_trust_the_egress_addresses_but_stay_off" {
  module {
    source = "../../modules/stack-source"
  }

  variables {
    stack_dir = "."
  }

  assert {
    condition     = can(regex("variable \"app_egress_ips\" \\{[^}]*default\\s*=\\s*\\[\\]", output.variables_tf))
    error_message = "app_egress_ips must default to an empty list so merging changes nothing"
  }

  assert {
    condition     = length(regexall("standing_ips\\s*=\\s*var\\.app_egress_ips", output.trusted_sources_tf)) == 2 && length(regexall("(?m)^\\s*enabled\\s*=\\s*false", output.trusted_sources_tf)) == 2
    error_message = "both database firewall calls must pass standing_ips = var.app_egress_ips and stay enabled = false"
  }

  assert {
    condition     = can(regex("check \"app_private_network_clusters_share_a_vpc\"", output.trusted_sources_tf)) && can(regex("module\\.postgres\\.private_network_uuid\\s*==\\s*module\\.redis\\.private_network_uuid", output.trusted_sources_tf))
    error_message = "the stack must check that Postgres and Valkey share a VPC when app_private_network is on"
  }

  assert {
    condition     = can(regex("variable \"app_egress_ips\" \\{[^}]*sensitive\\s*=\\s*true", output.variables_tf))
    error_message = "app_egress_ips must be sensitive so the addresses stay out of logs"
  }

  assert {
    condition     = can(regex("nonsensitive\\(length\\(var\\.app_egress_ips\\)\\)\\s*==\\s*0\\s*\\|\\|\\s*var\\.app_private_network", output.variables_tf))
    error_message = "app_egress_ips may be non-empty only when app_private_network is true"
  }

  assert {
    condition     = can(regex("standing_trusted_sources\" \\{\\s*value = \\{\\s*postgres = \\[for r in module\\.postgres_trusted_sources\\.standing_rule_summary : r\\]\\s*redis\\s*= \\[for r in module\\.redis_trusted_sources\\.standing_rule_summary : r\\]", output.outputs_tf)) && !can(regex("standing_rules", output.outputs_tf))
    error_message = "standing_trusted_sources must stay a non-sensitive tuple built from the address-free summary, so a plan with defaults reports no change"
  }
}
