mock_provider "digitalocean" {}

run "component_specific_image_tags" {
  command = plan

  variables {
    name                 = "image-tag-contract"
    environment          = "test"
    region               = "lon"
    repository_clone_url = "https://github.com/LAX-UK/monorepo"
    branch               = "main"
    deploy_source        = "image"
    image_tag            = "fallback-sha"
    docr_registry_name   = "lax-bid"
    components = [
      {
        name            = "api"
        kind            = "service"
        source_dir      = "apps/api"
        dockerfile_path = "apps/api/Dockerfile"
        http_port       = 3001
        instance_size   = "apps-s-1vcpu-0.5gb"
        instance_count  = 1
        image_tag       = "service-sha"
        env = [
          {
            key   = "SHOP_IDENTITY_BASE_URL"
            value = "$${shop-identity.PRIVATE_URL}"
            type  = "GENERAL"
            scope = "RUN_TIME"
          },
        ]
      },
      {
        name            = "worker"
        kind            = "worker"
        source_dir      = "apps/worker"
        dockerfile_path = "apps/worker/Dockerfile"
        instance_size   = "apps-s-1vcpu-0.5gb"
        instance_count  = 1
        image_tag       = "worker-sha"
        env             = []
      },
      {
        name            = "migrate"
        kind            = "job"
        source_dir      = "."
        dockerfile_path = "apps/api/Dockerfile"
        instance_size   = "apps-s-1vcpu-0.5gb"
        image_tag       = "job-sha"
        env             = []
      },
    ]
  }

  assert {
    condition     = digitalocean_app.this.spec[0].service[0].image[0].tag == "service-sha"
    error_message = "service must use its component-specific image tag"
  }

  assert {
    condition = one([
      for env in digitalocean_app.this.spec[0].service[0].env :
      env.value if env.key == "SHOP_IDENTITY_BASE_URL"
    ]) == "$${shop-identity.PRIVATE_URL}"
    error_message = "service environment must preserve App Platform bindable private URLs"
  }

  assert {
    condition     = digitalocean_app.this.spec[0].worker[0].image[0].tag == "worker-sha"
    error_message = "worker must use its component-specific image tag"
  }

  assert {
    condition     = digitalocean_app.this.spec[0].job[0].image[0].tag == "job-sha"
    error_message = "job must use its component-specific image tag"
  }
}
