variable "ip_address" {
  description = "Reserved global public IP of the site (google_compute_global_address.site[env].address at the root)"
  type        = string
}

variable "name" {
  description = "Base name of the load balancer's resources (i.e: 'dev-web-lb')"
  type        = string
}

variable "instance_group" {
  description = "VM group receiving the traffic (module.mig[\"web\"].instance_group)"
  type        = string
}

variable "health_check_id" {
  description = "Health check deciding which VMs are healthy (module.mig[\"web\"].health_check_id)"
  type        = string
}

variable "security_policy_id" {
  description = "Cloud Armor policy attached to the backend (module.cloud_armor.id)"
  type        = string
}

variable "domain" {
  description = "Our own domain for the site (i.e: 'dev.example.com'), its A record must point to the LB IP; null = <ip-with-dashes>.sslip.io, no domain or DNS zone needed"
  type        = string
  default     = null
}

variable "https_redirect" {
  description = "true = port 80 only redirects to HTTPS; turn on once the certificate is ACTIVE (until then HTTPS doesn't answer)"
  type        = bool
  default     = false
}
