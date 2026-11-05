variable "router_name" {
  description = "Name of the Cloud Router (i.e: 'dev-router'), no default"
  type        = string
}

variable "nat_name" {
  description = "Name of the Cloud NAT gateway (i.e: 'dev-nat'), no default"
  type        = string
}

variable "router_region" {
  description = "Region of the router and NAT, must match the subnets' region, no default"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC the router belongs to (i.e: module.vpc.id), no default"
  type        = string
}

variable "subnet_self_links" {
  description = "Self links of the subnets whose VMs get internet access through NAT"
  type        = list(string)
}
