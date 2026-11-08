variable "project_id" {
  description = "GCP project whose security events are collected"
  type        = string
}

variable "bucket_id" {
  description = "Name of the log bucket for security events"
  type        = string
  default     = "security-logs"
}

variable "retention_days" {
  description = "How long security events are kept"
  type        = number
  default     = 90
}

variable "notification_channels" {
  description = "Monitoring notification channel IDs; empty = incidents only show in the console"
  type        = list(string)
  default     = []
}
