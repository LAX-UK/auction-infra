output "id" { value = digitalocean_app.this.id }
output "urn" { value = digitalocean_app.this.urn }
output "default_ingress" { value = digitalocean_app.this.default_ingress }

# Non-secret view of the rendered spec, for plan-time contract tests. Environment values are left
# out on purpose.
output "spec_services" {
  value = [
    for s in digitalocean_app.this.spec[0].service : {
      name              = s.name
      http_port         = s.http_port
      instance_size     = s.instance_size_slug
      instance_count    = s.instance_count
      image_repository  = try(s.image[0].repository, null)
      image_tag         = try(s.image[0].tag, null)
      health_check_path = try(s.health_check[0].http_path, null)
    }
  ]
}

output "spec_domains" {
  value = [for d in digitalocean_app.this.spec[0].domain : d.name]
}

output "spec_ingress_rules" {
  value = flatten([
    for ingress in digitalocean_app.this.spec[0].ingress : [
      for r in ingress.rule : {
        component   = r.component[0].name
        authority   = try(r.match[0].authority[0].exact, null)
        path_prefix = try(r.match[0].path[0].prefix, null)
      }
    ]
  ])
}
