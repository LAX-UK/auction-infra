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
  description = "Hostnames taken offline while maintenance is enabled."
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
}

variable "worker_name" {
  type        = string
  default     = "lax-maintenance"
  description = "Cloudflare Worker script name."
}
