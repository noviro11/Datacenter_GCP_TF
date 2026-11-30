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
  description = "One entry per environment (dev, qa, prod). Each entry deploys a full datacenter in its own VPC."
  type = map(object({
    cidr = string
    flow_logs = optional(object({
      sampling = number
      interval = string
      metadata = string
    }))
    domain         = optional(string) // own domain for HTTPS; unset = <ip-with-dashes>.sslip.io
    https_redirect = optional(bool, false)
    sql = optional(object({
      tier                = optional(string, "db-f1-micro")
      availability_type   = optional(string, "ZONAL")
      deletion_protection = optional(bool, false)
    }), {})
    vms = optional(object({
      machine_type = optional(string, "e2-micro")
      min_replicas = optional(number, 1)
      max_replicas = optional(number, 3)
    }), {})
  }))

  validation {
    condition     = alltrue([for env in var.environments : can(cidrnetmask(env.cidr))])
    error_message = "Every environment cidr must be a valid CIDR ipv4, e.g. 10.2.0.0/16."
  }

  // NCC refuses spokes with overlapping ranges, and overlapping environments couldn't be told apart in the logs
  validation {
    condition = alltrue(flatten([
      for a, ea in var.environments : [
        for b, eb in var.environments : a == b || (
          cidrsubnet("${split("/", ea.cidr)[0]}/${min(tonumber(split("/", ea.cidr)[1]), tonumber(split("/", eb.cidr)[1]))}", 0, 0) !=
          cidrsubnet("${split("/", eb.cidr)[0]}/${min(tonumber(split("/", ea.cidr)[1]), tonumber(split("/", eb.cidr)[1]))}", 0, 0)
        )
      ]
    ]))
    error_message = "Environment cidrs must not overlap (i.e: dev 10.2.0.0/16, qa 10.3.0.0/16, prod 10.1.0.0/16)."
  }
}

variable "hub" {
  description = "Phase 2 hub VPC with the admins' bastion, connected to every environment through NCC (star); null = no hub"
  type = object({
    cidr = string
    flow_logs = optional(object({
      sampling = number
      interval = string
      metadata = string
      }), {
      sampling = 1
      interval = "INTERVAL_5_MIN"
      metadata = "INCLUDE_ALL_METADATA"
    })
  })
  default = null

  validation {
    condition     = var.hub == null || can(cidrnetmask(var.hub.cidr))
    error_message = "hub.cidr must be a valid CIDR ipv4, e.g. 10.0.0.0/16."
  }
}

variable "alert_emails" {
  description = "Who gets an email when an alert fires (site down, unexpected secret read); empty = incidents only show in the console"
  type        = list(string)
  default     = []
}
