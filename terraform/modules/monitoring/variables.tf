variable "environment" {
  type = string
}
variable "alert_email" {
  type        = string
  default     = ""
  description = "DigitalOcean team address, or a comma-separated list, for monitor and uptime alerts. Each must be a verified member of the DigitalOcean team. Leave empty to skip alert resources (checks are still created)."
}
variable "postgres_cluster_id" {
  type = string
}
variable "redis_cluster_id" {
  type = string
}
variable "uptime_targets" {
  type = map(string)
}
