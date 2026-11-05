variable "range_name" {
  description = "Name of the reserved range for Google services (i.e: 'dev-psa-range'), no default"
  type        = string
}

variable "ip_range" {
  description = "CIDR ipv4 range reserved for Google services (i.e: 10.2.240.0/20), must not overlap any subnet"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC peered with Google's service network (i.e: module.vpc.id), no default"
  type        = string
}
