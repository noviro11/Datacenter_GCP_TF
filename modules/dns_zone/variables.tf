variable "zone_name" {
  description = "Name of the zone resource (i.e: 'dev-internal')"
  type        = string
}

variable "dns_name" {
  description = "Domain of the zone, ending with a dot (i.e: 'dev.internal.')"
  type        = string

  validation {
    condition     = endswith(var.dns_name, ".")
    error_message = "dns_name must end with a dot, i.e: 'dev.internal.'."
  }
}

variable "network" {
  description = "VPC that can resolve the zone (module.vpc.id)"
  type        = string
}

variable "records" {
  description = "Name => private IP, map with fixed keys (i.e: { db = '10.2.240.3', app = '10.2.2.250' })"
  type        = map(string)
}
