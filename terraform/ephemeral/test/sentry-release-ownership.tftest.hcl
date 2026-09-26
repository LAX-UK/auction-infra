# Static contract: release identity must come from DOCR images, not App Platform env.
run "sentry_common_env_does_not_set_release" {
  command = plan

  assert {
    condition = !can(regex("key\\s*=\\s*\"SENTRY_RELEASE\"", file("${path.module}/sentry_remote_state.tf")))
    error_message = "sentry_remote_state.tf must not inject SENTRY_RELEASE into App Platform component env"
  }
}
