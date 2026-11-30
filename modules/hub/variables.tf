variable "project_id" {
  description = "GCP project of the hub"
  type        = string
}

variable "region" {
  description = "Region of the hub's subnet and bastion"
  type        = string
}

variable "cidr" {
  description = "CIDR ipv4 range of the hub VPC (i.e: 10.0.0.0/16); must not overlap any environment"
  type        = string
}

variable "flow_logs" {
  description = "VPC flow logs settings for the bastion subnet; null disables flow logs"
  type = object({
    sampling = number
    interval = string
    metadata = string
  })
  default = {
    sampling = 1
    interval = "INTERVAL_5_MIN"
    metadata = "INCLUDE_ALL_METADATA"
  }
}
