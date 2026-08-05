# Web Docker build args (CI → DOCR)

The `apps/web` Next.js app inlines `NEXT_PUBLIC_*` values at **build time**. When App
Platform pulls a prebuilt image from DOCR, those values must already be baked into
the image — they cannot be supplied only at runtime.

## Sources of truth

| Value | Source | Notes |
|---|---|---|
| Public URLs, `NEXT_PUBLIC_WEB_ORIGIN`, indexing flags | `<env>.env` in this directory | Must mirror `web_origin`, `api_public_url`, etc. in `terraform/ephemeral/<env>/main.tf` |
| Org module kill switch (prod only) | `NEXT_PUBLIC_FORCE_ORG_MODULE=hidden` in `prod.env` | Must mirror `org_module_hidden` in prod Terraform |
| GTM, consent banner, CSP report URI, CSP enforce | GitHub **repository/environment variables** | Same names as Terraform `TF_VAR_*` inputs |
| Turnstile site key | GitHub secret `TURNSTILE_SITE_KEY` (repo) | Public site key; secret key stays server-side only |
| Sentry client DSN | GitHub secret `SENTRY_DSN_WEB` (per env) | Same DSN Terraform binds as `NEXT_PUBLIC_SENTRY_DSN_WEB`; required for client error reporting in prebuilt images |
| Sentry release | CI git SHA | Passed as `SENTRY_RELEASE` at build time |
| Sentry upload token | GitHub secret `SENTRY_AUTH_TOKEN` (per env) | Passed via BuildKit secret mount at image build — **not** a Docker build-arg (never baked into layers) |
| Node runtime heap | `NODE_RUNTIME_HEAP_MB` build-arg | `384` (test / basic-xxs) or `768` (prod / professional-xs); caps V8 heap separately from build heap |

The private infra CI validates that `NEXT_PUBLIC_WEB_ORIGIN` in `<env>.env`
equals the matching Terraform `local.web_origin` on every relevant pull request
and push. The application image workflow checks out only this `web-build/`
directory with a short-lived, read-only GitHub App token.

## Changing a value

1. Update `<env>.env` (for committed public values) and/or the GitHub var/secret.
2. If the Terraform local changed too, update `<env>.env` to match.
3. Merge the change to `main`. The dispatch workflow detects which environment
   file changed and asks `LAX-UK/monorepo` to rebuild and deploy the matching app
   ref (`main` for test, `release` for prod).

No Terraform apply is needed for build-arg-only changes — only a new image build
and `doctl apps create-deployment`.

## GitHub App access

- `LAX-UK/monorepo` requires variable `INFRA_REPO_APP_ID` and secret
  `INFRA_REPO_APP_PRIVATE_KEY` for read-only access to this repository.
- This repository requires variable `MONOREPO_DISPATCH_APP_ID` and secret
  `MONOREPO_DISPATCH_APP_PRIVATE_KEY` to send repository-dispatch events to
  `LAX-UK/monorepo`.

Grant the read app `Contents: read` on `auction-infra`; grant the dispatch app
`Contents: write` on `monorepo`, which GitHub requires for repository dispatch.

## Rollback

Redeploy a known-good immutable SHA tag from DOCR, or use App Platform one-click
rollback. To revert web to DO source builds, restore `deploy_source = "github"` on
the web component and re-apply ephemeral Terraform.
