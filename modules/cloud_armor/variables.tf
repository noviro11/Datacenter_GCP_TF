variable "name" {
  description = "Name of the security policy (i.e: 'dev-armor')"
  type        = string
}

variable "requests_per_minute" {
  description = "Requests allowed per client IP per minute before Cloud Armor answers 429"
  type        = number
  default     = 100
}
