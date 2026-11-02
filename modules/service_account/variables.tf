variable "account_id" {
  description = "id of the account, no default"
  type        = string
  // default  = account.id
}

variable "display_name" {
  description = "dsiplay name of the account"
  type        = string
  default     = null
}

variable "roles" {
  description = "Project-level roles granted to this service account"
  type        = list(string)
  default     = []
}

variable "project_id" {
  description = "GCP project where the role grants are being applied"
  type        = string
}
