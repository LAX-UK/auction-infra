# Reads a stack's Terraform files so a test can assert on how the stack is wired without
# configuring providers or planning real resources.
terraform {
  required_version = "= 1.9.8"
}

variable "stack_dir" {
  type        = string
  description = "Directory of the stack whose files are read."
}

output "main_tf" {
  value = file("${var.stack_dir}/main.tf")
}

output "feature_settings_tf" {
  value = fileexists("${var.stack_dir}/feature_settings.tf") ? file("${var.stack_dir}/feature_settings.tf") : ""
}

output "variables_tf" {
  value = file("${var.stack_dir}/variables.tf")
}

output "outputs_tf" {
  value = file("${var.stack_dir}/outputs.tf")
}

output "cutover_settings_tf" {
  value = fileexists("${var.stack_dir}/cutover_settings.tf") ? file("${var.stack_dir}/cutover_settings.tf") : ""
}

output "trusted_sources_tf" {
  value = fileexists("${var.stack_dir}/trusted_sources.tf") ? file("${var.stack_dir}/trusted_sources.tf") : ""
}
