variable "subnet_name" {
  description = "Name of the subnet cretated (i.e: 'prod-web-subnet'), no default"
  type        = string
  // default  = "default-vpc_default-subnet"
}

variable "ip_range" {
  description = "CIDR ipv4 range for subnet (i.e: 10.0.1.0/24), no default"
  type        = string
  //default   = "10.0.0.0/24"
}

variable "subnet_region" {
  description = "Region that will host our subnet, no default"
  type        = string
  // default     = "northamerica-south1"
}

variable "vpc_id" {
  description = "VPC id where we are creating the subnet (i.e: 'google_compute_network.name-vpc.id'), no default"
  type        = string
  // default  = google_compute_network.default-vpc.id
}

variable "flow_logs" {
  description = "VPC flow logs settings; null disables flow logs"
  type = object({
    sampling = number
    interval = string
    metadata = string
  })
  default = null
}
