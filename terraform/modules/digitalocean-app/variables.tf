variable "name" {
  type = string
}
variable "environment" {
  type = string
}
variable "region" {
  type = string
}
variable "repository_clone_url" {
  type        = string
  description = "Canonical Git remote (HTTPS or SSH). Used to derive owner/repo slug for the github App source when github_repo is empty."
}
variable "github_repo" {
  type        = string
  default     = ""
  description = "GitHub slug owner/repo for App Platform github source. Empty parses repository_clone_url or defaults to LAX-UK/monorepo."
}
variable "vpc_id" {
  type        = string
  default     = null
  description = "UUID of a VPC to attach the app to for private networking. Null (default) leaves the app off the VPC and the spec unchanged. The VPC must be in the datacenter the app region maps to (lon -> lon1). Cannot be combined with dedicated egress IPs. Any change redeploys the app."
}
variable "branch" {
  type = string
}

variable "deploy_source" {
  type        = string
  default     = "github"
  description = "Where App Platform pulls each component from. 'github' = build from the repo on DO (default, current behavior). 'image' = pull a prebuilt image from DOCR (CI builds + pushes; DO only pulls). Switch to 'image' only after the registry exists and the images have been pushed at least once."
  validation {
    condition     = contains(["github", "image"], var.deploy_source)
    error_message = "deploy_source must be either \"github\" or \"image\"."
  }
}

variable "image_tag" {
  type        = string
  default     = ""
  description = "Default DOCR tag for image-backed components. Release workflows set immutable commit-SHA overrides for traffic-bearing components; empty remains a legacy environment-tag fallback."
}

variable "docr_registry_name" {
  type        = string
  default     = ""
  description = "Account DOCR registry name (e.g. lax-bid). Required when deploy_source = image so Terraform matches the App Platform API and avoids full-spec churn on apply."
}

variable "components" {
  type = list(object({
    name                               = string
    kind                               = string
    source_dir                         = string
    dockerfile_path                    = string
    run_command                        = optional(string)
    http_port                          = optional(number)
    instance_size                      = string
    instance_count                     = optional(number)
    health_check_path                  = optional(string)
    health_check_initial_delay_seconds = optional(number)
    health_check_period_seconds        = optional(number)
    internal_ports                     = optional(list(number))
    domain                             = optional(string)
    primary_domain                     = optional(bool, false)
    autoscaling = optional(object({
      min_instance_count = number
      max_instance_count = number
      cpu_percent        = number
    }))
    # DOCR repository name (within the account registry) used when
    # deploy_source = "image". Defaults to "lax-<environment>-<name>".
    image_repository = optional(string)
    # Optional immutable tag override. Empty inherits module image_tag.
    image_tag = optional(string)
    # Per-component override of the module-level deploy_source. Null = inherit
    # (all components including web use DOCR when app_deploy_source = "image").
    deploy_source = optional(string)
    env = list(object({
      key   = string
      value = string
      type  = string
      scope = string
    }))
  }))
  sensitive = true
}

variable "path_routes" {
  type = list(object({
    authority   = string
    path_prefix = string
    component   = string
  }))
  default     = []
  description = "Path-scoped ingress rules evaluated before per-domain catch-all rules (e.g. lax.bid/q -> api)."
}
