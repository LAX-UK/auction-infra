variable "digitalocean_token" {
  type      = string
  sensitive = true
}
variable "cloudflare_api_token" {
  type      = string
  sensitive = true
}
variable "cloudflare_account_id" {
  type      = string
  sensitive = true
}

variable "maintenance_enabled" {
  type        = bool
  default     = false
  description = "Put the test Bid, api, auth, ws and account hosts behind the maintenance page. Off outside a rehearsal."
}

variable "maintenance_allowed_ips" {
  type        = list(string)
  default     = []
  description = "Staff IPv4/IPv6 addresses or CIDR ranges that bypass the maintenance page. Required when maintenance_enabled is true."
  sensitive   = true
}

variable "maintenance_back_by" {
  type        = string
  default     = ""
  description = "Time of day (HH:MM, GMT) the maintenance page gives as when the site is back. Empty shows \"back shortly\"."
}
