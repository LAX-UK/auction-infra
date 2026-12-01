# Private bucket for "Download my data" copies (docs/runbooks/subject-data-export.md in the
# monorepo): personal data only, its own bucket and its own keys, never the media keys. Objects
# expire after 8 days, behind the 7-day download window and the hourly purge job.
locals {
  subject_export_bucket   = "lax-subject-exports"
  subject_export_endpoint = "https://${local.region}.digitaloceanspaces.com"
}

resource "digitalocean_spaces_bucket" "subject_exports" {
  name   = local.subject_export_bucket
  region = local.region
  acl    = "private"

  lifecycle_rule {
    id      = "expire-personal-exports"
    enabled = true
    prefix  = "subject-exports/"

    expiration {
      days = 8
    }

    abort_incomplete_multipart_upload_days = 1
  }
}

# The worker writes each copy and deletes it on expiry: Spaces' readwrite permission covers both.
resource "digitalocean_spaces_key" "subject_export_write" {
  name = "lax-prod-subject-export-write"

  grant {
    bucket     = digitalocean_spaces_bucket.subject_exports.name
    permission = "readwrite"
  }
}

# The sign-in service only signs short-lived downloads, so its key reads.
resource "digitalocean_spaces_key" "subject_export_read" {
  name = "lax-prod-subject-export-read"

  grant {
    bucket     = digitalocean_spaces_bucket.subject_exports.name
    permission = "read"
  }
}
