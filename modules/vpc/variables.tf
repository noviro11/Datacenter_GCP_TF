variable "vpc_name" {
  description = "name of the VPC (i.e: 'default-vpc'), no default"
  type        = string
  //default   = "default-vpc"
}

variable "routing_mode" {
  description = "How Cloud Router shares dynamic routes: REGIONAL (only in its own region) or GLOBAL (all regions). Subnet auto-creation is auto_create_subnetworks, not this"
  type        = string
  default     = "REGIONAL"
}
