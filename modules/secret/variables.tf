variable "secret_id" {
  description = "Name of the secret in Secret Manager (i.e: 'dev-db-password')"
  type        = string
}

variable "location" {
  description = "Region where the secret is stored (only replica)"
  type        = string
}

variable "length" {
  description = "Length of the generated password"
  type        = number
  default     = 32
}

variable "accessors" {
  description = "Who can read the secret, label => member (i.e: { app = 'serviceAccount:dev-app-sa@...' })"
  type        = map(string)
  default     = {}
}
