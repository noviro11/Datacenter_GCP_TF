variable "project_id" {
  description = "GCP project of the service agent"
  type        = string
}

variable "service" {
  description = "API whose service agent is needed (i.e: 'sqladmin.googleapis.com'), no default"
  type        = string
}
