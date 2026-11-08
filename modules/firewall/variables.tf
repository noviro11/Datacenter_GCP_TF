variable "vpc_id" {
  description = "ID of the vpc the rules will apply to (i.e: module.vpc.id), no default"
  type        = string
}

variable "rules" {
  description = "Firewall rules (ingress by default, or egress); each one targets VMs by service account"
  type = list(object({
    name                    = string
    direction               = optional(string, "INGRESS")
    destination_ranges      = optional(list(string)) // EGRESS only
    priority                = optional(number, 1000)
    action                  = optional(string, "allow")
    protocol                = optional(string, "tcp")
    ports                   = optional(list(string))
    source_ranges           = optional(list(string))
    source_service_accounts = optional(list(string))
    target_service_accounts = optional(list(string))
    log                     = optional(bool, false)
  }))

  validation {
    condition     = alltrue([for rule in var.rules : contains(["allow", "deny"], rule.action)])
    error_message = "Every rule action must be 'allow' or 'deny'."
  }

  validation {
    condition     = alltrue([for rule in var.rules : contains(["INGRESS", "EGRESS"], rule.direction)])
    error_message = "Every rule direction must be 'INGRESS' or 'EGRESS'."
  }
}
