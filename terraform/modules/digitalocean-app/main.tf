terraform {
  required_version = "= 1.9.8"

  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "= 2.85.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "= 4.45.0"
    }
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "= 1.23.0"
    }
    sentry = {
      source  = "jianyuan/sentry"
      version = "= 0.13.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.11"
    }
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

locals {
  _components = nonsensitive(var.components)
  services    = { for c in local._components : c.name => c if c.kind == "service" }
  workers     = { for c in local._components : c.name => c if c.kind == "worker" }
  jobs        = { for c in local._components : c.name => c if c.kind == "job" }
  domains     = { for c in local._components : c.name => c if try(c.domain, null) != null }

  # Private GitHub repos must use github { ... } (DO GitHub App), not git { repo_clone_url } (unauthenticated HTTPS).
  _repo_from_https = try(regex("^https://github\\.com/([^/]+/[^/.]+)(?:\\.git)?/?$", trimspace(var.repository_clone_url))[0], null)
  _repo_from_ssh   = try(regex("^git@github\\.com:([^/]+/[^/.]+)(?:\\.git)?$", trimspace(var.repository_clone_url))[0], null)
  github_repo = coalesce(
    trimspace(var.github_repo) != "" ? trimspace(var.github_repo) : null,
    local._repo_from_https,
    local._repo_from_ssh,
    "LAX-UK/monorepo",
  )

  # Legacy default for components without an immutable per-component override.
  image_tag = var.image_tag != "" ? var.image_tag : var.environment
}

resource "digitalocean_app" "this" {
  deployment_per_page = 5

  timeouts {
    create = "90m"
  }

  spec {
    name   = var.name
    region = var.region

    # Optional private networking. Null (default) renders no vpc block, so the spec is unchanged.
    # The app can only join a VPC in its mapped datacenter (region "lon" maps to lon1).
    dynamic "vpc" {
      for_each = var.vpc_id == null ? [] : [var.vpc_id]
      content {
        id = vpc.value
      }
    }

    dynamic "service" {
      for_each = local.services

      content {
        name               = service.value.name
        source_dir         = service.value.source_dir
        dockerfile_path    = service.value.dockerfile_path
        http_port          = service.value.http_port
        internal_ports     = service.value.internal_ports
        instance_size_slug = service.value.instance_size
        instance_count     = service.value.autoscaling == null ? service.value.instance_count : null

        dynamic "autoscaling" {
          for_each = service.value.autoscaling == null ? [] : [service.value.autoscaling]
          content {
            min_instance_count = autoscaling.value.min_instance_count
            max_instance_count = autoscaling.value.max_instance_count
            metrics {
              cpu {
                percent = autoscaling.value.cpu_percent
              }
            }
          }
        }

        dynamic "github" {
          for_each = coalesce(service.value.deploy_source, var.deploy_source) == "github" ? [1] : []
          content {
            repo           = local.github_repo
            branch         = var.branch
            deploy_on_push = false
          }
        }

        dynamic "image" {
          for_each = coalesce(service.value.deploy_source, var.deploy_source) == "image" ? [1] : []
          content {
            registry_type = "DOCR"
            registry      = var.docr_registry_name
            repository    = coalesce(service.value.image_repository, "lax-${var.environment}-${service.value.name}")
            tag           = coalesce(service.value.image_tag, local.image_tag)
          }
        }

        dynamic "env" {
          for_each = { for env in service.value.env : env.key => env }

          content {
            key   = env.value.key
            value = env.value.value
            type  = env.value.type
            scope = env.value.scope
          }
        }

        dynamic "health_check" {
          for_each = service.value.health_check_path == null ? [] : [service.value]

          content {
            http_path             = health_check.value.health_check_path
            initial_delay_seconds = health_check.value.health_check_initial_delay_seconds
            period_seconds        = health_check.value.health_check_period_seconds
          }
        }
      }
    }

    dynamic "worker" {
      for_each = local.workers

      content {
        name               = worker.value.name
        source_dir         = worker.value.source_dir
        dockerfile_path    = worker.value.dockerfile_path
        instance_size_slug = worker.value.instance_size
        instance_count     = worker.value.instance_count

        dynamic "github" {
          for_each = coalesce(worker.value.deploy_source, var.deploy_source) == "github" ? [1] : []
          content {
            repo           = local.github_repo
            branch         = var.branch
            deploy_on_push = false
          }
        }

        dynamic "image" {
          for_each = coalesce(worker.value.deploy_source, var.deploy_source) == "image" ? [1] : []
          content {
            registry_type = "DOCR"
            registry      = var.docr_registry_name
            repository    = coalesce(worker.value.image_repository, "lax-${var.environment}-${worker.value.name}")
            tag           = coalesce(worker.value.image_tag, local.image_tag)
          }
        }

        dynamic "env" {
          for_each = { for env in worker.value.env : env.key => env }

          content {
            key   = env.value.key
            value = env.value.value
            type  = env.value.type
            scope = env.value.scope
          }
        }
      }
    }

    dynamic "job" {
      for_each = local.jobs

      content {
        name               = job.value.name
        source_dir         = job.value.source_dir
        dockerfile_path    = job.value.dockerfile_path
        instance_size_slug = job.value.instance_size
        instance_count     = 1
        kind               = "PRE_DEPLOY"
        # The API runner image is `FROM node:22-alpine` without corepack/pnpm,
        # so invoke the compiled migrator with node directly. `packages/db/dist`
        # is produced by turbo `^build` and copied into the runner stage.
        run_command = coalesce(job.value.run_command, "node packages/db/dist/migrate-prod.js")

        dynamic "github" {
          for_each = coalesce(job.value.deploy_source, var.deploy_source) == "github" ? [1] : []
          content {
            repo           = local.github_repo
            branch         = var.branch
            deploy_on_push = false
          }
        }

        dynamic "image" {
          for_each = coalesce(job.value.deploy_source, var.deploy_source) == "image" ? [1] : []
          content {
            registry_type = "DOCR"
            registry      = var.docr_registry_name
            repository    = coalesce(job.value.image_repository, "lax-${var.environment}-${job.value.name}")
            tag           = coalesce(job.value.image_tag, local.image_tag)
          }
        }

        dynamic "env" {
          for_each = { for env in job.value.env : env.key => env }

          content {
            key   = env.value.key
            value = env.value.value
            type  = env.value.type
            scope = env.value.scope
          }
        }
      }
    }

    dynamic "domain" {
      for_each = local.domains

      content {
        name = domain.value.domain
        type = try(domain.value.primary_domain, false) ? "PRIMARY" : "ALIAS"
        # `zone` is intentionally omitted: lax.bid lives on Cloudflare, not DO Networking.
        # Setting `zone` makes DO try DNS-01 against a zone it doesn't control and to verify
        # ownership by resolving the CNAME target (which is Cloudflare anycast through the
        # orange-cloud), so the domain stays PENDING and the edge returns 530.
      }
    }

    # Without host-scoped rules, every HTTP service defaults to path "/" on shared ingress → 400 duplicate prefix.
    ingress {
      dynamic "rule" {
        for_each = var.path_routes

        content {
          component {
            name                 = rule.value.component
            preserve_path_prefix = true
          }
          match {
            authority {
              exact = rule.value.authority
            }
            path {
              prefix = rule.value.path_prefix
            }
          }
        }
      }

      dynamic "rule" {
        for_each = local.domains

        content {
          component {
            name = rule.value.name
          }
          match {
            authority {
              exact = rule.value.domain
            }
            path {
              prefix = "/"
            }
          }
        }
      }
    }
  }
}
