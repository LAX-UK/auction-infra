locals {
  apps = {
    web = {
      platform             = "javascript-nextjs"
      traces_sample_rate   = 0.05
      profiles_sample_rate = 0.05
      public_dsn           = true
      p95_ms               = 1500
    }
    api = {
      platform             = "node"
      traces_sample_rate   = 0.10
      profiles_sample_rate = 0.05
      public_dsn           = false
      p95_ms               = 800
    }
    auth = {
      platform             = "node"
      traces_sample_rate   = 0.10
      profiles_sample_rate = 0.05
      public_dsn           = false
      p95_ms               = 800
    }
    ws = {
      platform             = "node"
      traces_sample_rate   = 0.05
      profiles_sample_rate = 0
      public_dsn           = false
      p95_ms               = 200
    }
    worker = {
      platform             = "node"
      traces_sample_rate   = 0.10
      profiles_sample_rate = 0
      public_dsn           = false
      p95_ms               = null
    }
    art = {
      platform             = "javascript-nextjs"
      traces_sample_rate   = 0.05
      profiles_sample_rate = 0.05
      public_dsn           = true
      p95_ms               = 1500
    }
    shop = {
      platform             = "javascript-nextjs"
      traces_sample_rate   = 0.05
      profiles_sample_rate = 0.05
      public_dsn           = true
      p95_ms               = 1500
    }
    shop-api = {
      platform             = "node"
      traces_sample_rate   = 0.10
      profiles_sample_rate = 0.05
      public_dsn           = false
      p95_ms               = 800
    }
    shop-identity = {
      platform             = "node"
      traces_sample_rate   = 0.10
      profiles_sample_rate = 0.05
      public_dsn           = false
      p95_ms               = 800
    }
  }

  routing = {
    prod = {
      critical = ["slack_alerts_engineering", "pagerduty_primary", "email_support"]
      warning  = ["slack_alerts_engineering"]
    }
    test = {
      critical = ["slack_alerts_engineering"]
      warning  = ["slack_alerts_engineering"]
    }
  }

  # Slugs exported to worker env; monitors upserted by SDK check-ins (provider v0.14.13 has no sentry_cron_monitor).
  worker_crons = {
    payout-settlement = {
      schedule       = "0 9 * * 1"
      checkin_margin = 5
      max_runtime    = 30
      timezone       = "UTC"
    }
    email-outbox-drain = {
      schedule       = "* * * * *"
      checkin_margin = 2
      max_runtime    = 5
      timezone       = "UTC"
    }
    marketing-outbox-poller = {
      schedule       = "* * * * *"
      checkin_margin = 2
      max_runtime    = 5
      timezone       = "UTC"
    }
    gc-pending-uploads = {
      schedule       = "0 * * * *"
      checkin_margin = 5
      max_runtime    = 30
      timezone       = "UTC"
    }
    impersonation-sweeper = {
      schedule       = "0 */6 * * *"
      checkin_margin = 10
      max_runtime    = 30
      timezone       = "UTC"
    }
    purge-expired-verifications = {
      schedule       = "0 */6 * * *"
      checkin_margin = 10
      max_runtime    = 30
      timezone       = "UTC"
    }
    purge-soft-deleted-users = {
      schedule       = "0 3 * * 0"
      checkin_margin = 15
      max_runtime    = 60
      timezone       = "UTC"
    }
    purge-marketing-click-ids = {
      schedule       = "0 4 * * *"
      checkin_margin = 10
      max_runtime    = 30
      timezone       = "UTC"
    }
    purge-failed-job-payloads = {
      schedule       = "0 2 * * *"
      checkin_margin = 10
      max_runtime    = 30
      timezone       = "UTC"
    }
    # Daily repeat counted from worker start (BullMQ `every`), so the hour drifts; the wide
    # margin keeps a restart from reading as a missed check-in.
    purge-email-snapshots = {
      schedule       = "0 2 * * *"
      checkin_margin = 720
      max_runtime    = 30
      timezone       = "UTC"
    }
    # Held enquiry email purge, daily 03:40 London (ENQUIRY_QUARANTINE_PURGE_PATTERN).
    purge-enquiry-inbound-quarantine = {
      schedule       = "40 3 * * *"
      checkin_margin = 30
      max_runtime    = 30
      timezone       = "Europe/London"
    }
    # Zoho listing sale-start pass, every 15 minutes (SALE_START_PASS_INTERVAL_MS).
    zoho-listing-sale-start = {
      schedule       = "*/15 * * * *"
      checkin_margin = 5
      max_runtime    = 10
      timezone       = "UTC"
    }
  }

  inbound_filters = toset([
    "browser-extensions",
    "legacy-browsers",
    "localhost",
    "web-crawlers",
    "filtered-transaction",
  ])
}
