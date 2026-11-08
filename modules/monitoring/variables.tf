variable "name" {
  description = "Environment name, used in the check and alert names (i.e: 'dev')"
  type        = string
}

variable "project_id" {
  description = "GCP project of the uptime check"
  type        = string
}

variable "host" {
  description = "Public IP or host name of the site (module.external_lb.ip_address)"
  type        = string
}

variable "expected_content" {
  description = "Text the page must contain for the check to pass"
  type        = string
  default     = "GCP Datacenter"
}

variable "notification_channels" {
  description = "Monitoring notification channel IDs (i.e: an email channel); empty = incidents only show in the console"
  type        = list(string)
  default     = []
}
