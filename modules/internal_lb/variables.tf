variable "name" {
  description = "Base name of the load balancer's resources (i.e: 'dev-app-ilb')"
  type        = string
}

variable "region" {
  description = "Region of the load balancer (same as the VMs)"
  type        = string
}

variable "network" {
  description = "VPC the load balancer lives in (module.vpc.id)"
  type        = string
}

variable "subnetwork" {
  description = "Subnet its private IP is taken from (i.e: the app subnet)"
  type        = string
}

variable "ip_address" {
  description = "Fixed private IP of the load balancer, inside the subnet (i.e: '10.2.2.250')"
  type        = string
}

variable "instance_group" {
  description = "VM group receiving the traffic (module.mig[\"app\"].instance_group)"
  type        = string
}

variable "health_check_id" {
  description = "Health check deciding which VMs are healthy (module.mig[\"app\"].health_check_id)"
  type        = string
}

variable "port" {
  description = "Port the load balancer listens on and forwards to"
  type        = number
}
