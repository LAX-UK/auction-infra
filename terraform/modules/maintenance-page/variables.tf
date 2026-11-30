variable "account_id" {
  type        = string
  description = "Cloudflare account that owns the Worker script."
}

variable "zone_id" {
  type        = string
  description = "Cloudflare zone the hosts belong to."
}

variable "hosts" {
  type        = list(string)
  description = "Hostnames taken offline while maintenance is enabled. Never auctions.lax.bid, which keeps serving the live LAX Auctions sale."

  validation {
    condition     = !contains([for host in var.hosts : lower(host)], "auctions.lax.bid")
    error_message = "auctions.lax.bid must not be put behind the maintenance page; it serves the live LAX Auctions sale."
  }
}

variable "enabled" {
  type        = bool
  default     = false
  description = "Route every listed host through the maintenance Worker."
}

variable "allowed_ips" {
  type        = list(string)
  default     = []
  description = "Staff IPv4/IPv6 addresses or CIDR ranges that bypass the maintenance page."
  sensitive   = true
}

variable "worker_name" {
  type        = string
  default     = "lax-maintenance"
  description = "Cloudflare Worker script name."
}

variable "back_by" {
  type        = string
  default     = ""
  description = "Time of day (HH:MM, GMT) shown as when the site is back. Empty shows \"back shortly\"."

  validation {
    condition     = can(regex("^([0-9]{2}:[0-9]{2})?$", var.back_by))
    error_message = "back_by must be empty or HH:MM, for example 07:00."
  }
}
