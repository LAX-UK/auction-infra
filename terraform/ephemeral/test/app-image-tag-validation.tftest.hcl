# Static contract: image deploys must pin immutable monorepo SHAs, not rolling env tags.
run "app_image_tag_validation_present" {
  assert {
    condition = can(regex(
      "app_deploy_source != \"image\"",
      file("${path.module}/variables.tf"),
    ))
    error_message = "variables.tf must validate app_image_tag when app_deploy_source is image"
  }

  assert {
    condition = can(regex(
      "\\^\\[0-9a-f\\]\\{40\\}\\$",
      file("${path.module}/variables.tf"),
    ))
    error_message = "app_image_tag validation must require a 40-character git SHA"
  }
}

# Per-component pins let a selective app deploy leave each monorepo component on its own SHA.
run "per_component_image_tags_validated_and_wired" {
  assert {
    condition = alltrue([
      for name in ["web", "api", "ws", "worker", "migrate", "auth"] :
      can(regex("variable \"${name}_image_tag\"", file("${path.module}/variables.tf"))) &&
      can(regex("image_tag\\s+= local\\.${name}_image_tag", file("${path.module}/main.tf")))
    ])
    error_message = "web/api/ws/worker/migrate/auth must each declare a validated *_image_tag variable and pass it to the component"
  }
}
