variable "name" {
  description = "Name of the NCC hub (i.e: 'datacenter-hub')"
  type        = string
}

variable "center_vpc" {
  description = "Self link of the hub VPC (center spoke: talks to every edge)"
  type        = string
}

variable "edge_vpcs" {
  description = "Environment => self link of its VPC; edges only talk to the center, never to each other"
  type        = map(string)
}
