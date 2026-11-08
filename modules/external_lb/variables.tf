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
