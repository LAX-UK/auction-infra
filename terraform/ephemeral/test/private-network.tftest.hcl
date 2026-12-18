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
    condition     = can(regex("output \"database_url_auth\" \\{\\s*value\\s*=\\s*local\\.database_url_auth", output.outputs_tf)) && can(regex("output \"redis_uri\"[^}]*module\\.redis\\.uri|module\\.redis\\.uri", output.outputs_tf)) && !can(regex("private", output.outputs_tf))
    error_message = "stack outputs used by CI must keep public hosts"
  }
}
