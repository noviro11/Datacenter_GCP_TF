variable "project_id" {
  description = "GCP project where every environment is deployed"
  type        = string
}

variable "region" {
  description = "GCP region for all regional resources (subnets, VMs, Cloud SQL, load balancers)"
  type        = string
}

variable "ssh_admins" {
  description = "Who can SSH to the VMs through IAP (i.e: 'group:admins@example.com'), empty = nobody"
  type        = list(string)
  default     = []
}

variable "environments" {
  description = "One entry per environment (dev, prod, ...). Each entry deploys a full datacenter in its own VPC."
  type = map(object({
    cidr = string
    flow_logs = optional(object({
      sampling = number
      interval = string
      metadata = string
    }))
  }))

  validation {
    condition     = alltrue([for env in var.environments : can(cidrnetmask(env.cidr))])
    error_message = "Every environment cidr must be a valid CIDR ipv4, e.g. 10.2.0.0/16."
  }
}
