variable "project_id" {
  description = "GCP project whose security events are collected"
  type        = string
}

variable "bucket_id" {
  description = "Prefix of the log bucket name, a random suffix is added (i.e: 'security-logs' => 'security-logs-1a2b')"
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
