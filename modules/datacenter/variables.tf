variable "env" {
  description = "Environment name (i.e: 'dev', 'prod' or 'qa'), set as prefix for every resource name inside the environment (i.e: 'dev-vpc', 'prod-vpc', etc.)"
  type        = string
}

variable "project_id" {
  description = "GCP project where the environment is deployed"
  type        = string
}

variable "region" {
  description = "GCP region for all regional resources (subnets, VMs, Cloud SQL, load balancers)"
  type        = string
}

variable "cidr" {
  description = "CIDR ipv4 range for the whole environment (i.e: 10.2.0.0/16), split into one /24 later per subnet"
  type        = string
}

variable "sql_service_agent" {
  description = "IAM member of Google's Cloud SQL agent (serviceAccount:service-<number>@gcp-sa-cloud-sql...), allowed to use the KMS key"
  type        = string
}

variable "flow_logs" {
  description = "VPC flow logs settings for the subnets; null disables flow logs"
  type = object({
    sampling = number
    interval = string
    metadata = string
  })
  default = null
}

variable "domain" {
  description = "Our own domain for the site (its A record must point to the LB IP); null = <ip-with-dashes>.sslip.io for HTTPS"
  type        = string
  default     = null
}

variable "https_redirect" {
  description = "true = port 80 redirects to HTTPS; turn on once the managed certificate is ACTIVE"
  type        = bool
  default     = false
}

variable "sql" {
  description = "Cloud SQL sizing and safety: dev = small and deletable, prod = REGIONAL (HA) and deletion_protection on"
  type = object({
    tier                = optional(string, "db-f1-micro")
    availability_type   = optional(string, "ZONAL")
    deletion_protection = optional(bool, false)
  })
  default = {}
}

variable "vms" {
  description = "VM size and number of VMs per tier (same for web and app)"
  type = object({
    machine_type = optional(string, "e2-micro")
    min_replicas = optional(number, 1)
    max_replicas = optional(number, 3)
  })
  default = {}
}

variable "admin_ranges" {
  description = "Private ranges allowed to SSH to the VMs besides IAP (i.e: the hub's bastion subnet); empty = IAP only"
  type        = list(string)
  default     = []
}

variable "notification_channels" {
  description = "Monitoring notification channel IDs for the environment's alerts; empty = incidents only show in the console"
  type        = list(string)
  default     = []
}

variable "site_ip" {
  description = "Reserved global public IP of this environment's site (from the root, so every environment can link to the others)"
  type        = string
}

variable "sites" {
  description = "Every environment's site, for the demo page's switcher and comparison: env => { url, cidr, vms, sql }"
  type = map(object({
    url  = string
    cidr = string
    vms  = object({ machine_type = string, min_replicas = number, max_replicas = number })
    sql  = object({ tier = string, availability_type = string, deletion_protection = bool })
  }))
  default = {}
}
