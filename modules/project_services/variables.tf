variable "project_id" {
  description = "GCP project where the APIs are enabled"
  type        = string
}

variable "services" {
  description = "APIs to enable (i.e: 'compute.googleapis.com')"
  type        = list(string)
}
