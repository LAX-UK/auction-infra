variable "enabled" {
  type        = bool
  default     = false
  description = "Create the firewall. Off by default so a caller opts in per cluster."
}

variable "cluster_id" {
  type        = string
  description = "Managed database cluster (Postgres or Valkey) the firewall protects."
}

variable "app_id" {
  type        = string
  description = "App Platform app that is the standing trusted source of the cluster while standing_ips is empty. Still required when standing_ips is set (unused for the rules then)."

  validation {
    condition     = length(trimspace(var.app_id)) > 0
    error_message = "app_id must not be empty: a firewall without the app rule would shut the app out."
  }
}

variable "standing_ips" {
  type        = list(string)
  default     = []
  sensitive   = true
  description = "The app's VPC egress private addresses. When non-empty the standing rules are one ip_addr rule per address INSTEAD of the app rule; when empty the standing rule is the app rule. Single private IPv4 addresses (10/8, 172.16/12 or 192.168/16; x.x.x.x or x.x.x.x/32). At most 5, no duplicates. Sensitive so the addresses stay out of logs. A change replaces the firewall (see the replacement window in main.tf)."

  validation {
    condition     = alltrue([for ip in var.standing_ips : can(regex("^((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])\\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])(/32)?$", ip))])
    error_message = "standing_ips must be single IPv4 addresses (x.x.x.x or x.x.x.x/32)."
  }

  validation {
    condition = alltrue([
      for ip in var.standing_ips :
      can(regex("^(10\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.|192\\.168\\.)", ip))
    ])
    error_message = "standing_ips must be private addresses: 10/8, 172.16/12 or 192.168/16."
  }

  validation {
    condition     = length(var.standing_ips) <= 5
    error_message = "standing_ips holds the app's egress addresses; at most 5."
  }

  validation {
    condition     = length(distinct([for ip in var.standing_ips : trimsuffix(ip, "/32")])) == length(var.standing_ips)
    error_message = "standing_ips must not contain duplicates (an address and the same address with /32 count as one)."
  }
}

variable "bootstrap_trusted_ips" {
  type        = list(string)
  default     = []
  sensitive   = true
  description = "Address of the job that creates the firewall, so it keeps access after its own apply. Single IPv4 addresses (optionally /32) only. Used at creation only: later changes are ignored."

  validation {
    condition     = alltrue([for ip in var.bootstrap_trusted_ips : can(regex("^((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])\\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])(/32)?$", ip))])
    error_message = "bootstrap_trusted_ips must be single IPv4 addresses (x.x.x.x or x.x.x.x/32)."
  }

  validation {
    condition = alltrue([
      for ip in var.bootstrap_trusted_ips :
      !can(regex("^(0\\.|10\\.|127\\.|169\\.254\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.|192\\.168\\.|22[4-9]\\.|2[3-5][0-9]\\.)", ip))
    ])
    error_message = "bootstrap_trusted_ips must be public addresses: no 0/8, private (10/8, 172.16/12, 192.168/16), loopback, link-local, multicast, reserved or broadcast."
  }

  validation {
    condition     = length(var.bootstrap_trusted_ips) <= 5
    error_message = "bootstrap_trusted_ips holds the creating job only; at most 5 addresses."
  }
}
