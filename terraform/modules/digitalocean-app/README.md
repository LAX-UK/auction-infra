# digitalocean-app

Creates one DigitalOcean App Platform app with services, workers, a pre-deploy Job, env vars, and per-component domain attachments.

## Deploy source

Each component inherits the module-level `deploy_source` (`github` or `image`) unless overridden per component. When `deploy_source = "image"`, the spec pins to `registry.digitalocean.com/<docr_registry_name>/lax-<environment>-<name>:<image_tag>` (default tag = environment name, e.g. `prod`). Set `docr_registry_name` to match the live App Platform API or Terraform will plan full image-block replacements on every apply.

App Platform uses the `lon` region slug in API responses even when Postgres/Spaces use `lon1`; pass `region = "lon"` for the app module and keep `lon1` for data-plane modules.

The `digitalocean_app` resource waits up to **90 minutes** for deployment completion (provider default is 30m). Recovery chains that toggle SSF after a full image pin deploy need this headroom when the pre-deploy migrate job runs again.

CI (`.github/workflows/build-images.yml`) builds and pushes all six components, including `web`. Web build-time `NEXT_PUBLIC_*` values are documented in [`web-build/README.md`](../../../web-build/README.md).
