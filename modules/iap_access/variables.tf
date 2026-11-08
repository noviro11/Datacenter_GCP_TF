variable "project_id" {
  description = "GCP project where the IAP and OS Login grants are applied"
  type        = string
}

variable "members" {
  description = "Who can SSH to the VMs through IAP (i.e: 'group:admins@example.com', 'user:jane@example.com'), empty = nobody"
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for m in var.members : can(regex("^(user|group|serviceAccount):", m))])
    error_message = "Every member must start with 'user:', 'group:' or 'serviceAccount:'."
  }
}
