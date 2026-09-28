# Static contract: image deploys must pin immutable monorepo SHAs, not rolling env tags.
run "app_image_tag_validation_present" {
  command = plan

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
