variable "zone_name" {
  description = "Name of the zone resource (i.e: 'public-example-com')"
  type        = string
}

variable "dns_name" {
  description = "Domain of the zone, ending with a dot (i.e: 'example.com.')"
  type        = string

  validation {
    condition     = endswith(var.dns_name, ".")
    error_message = "dns_name must end with a dot, i.e: 'example.com.'."
  }
}

variable "records" {
  description = "Name => public IP, map with fixed keys (i.e: { dev = '34.1.2.3', qa = '34.4.5.6' })"
  type        = map(string)
}
