variable "vpc_name" {
  description = "name of the VPC (i.e: 'default-vpc'), no default"
  type        = string
  //default   = "default-vpc"
}

variable "routing_mode" {
  description = "How cloud router manages dynamic routes, leave default(REGIONAL = no auto-generate subnets)"
  type        = string
  default     = "REGIONAL"
}
