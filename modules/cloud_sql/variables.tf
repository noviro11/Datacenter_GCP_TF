variable "instance_name" {
  description = "Prefix of the instance name, a random suffix is added (i.e: 'dev-sql' => 'dev-sql-1a2b')"
  type        = string
}

variable "region" {
  description = "Region of the instance; must match the KMS key's region"
  type        = string
}

variable "database_version" {
  description = "Database engine and version"
  type        = string
  default     = "POSTGRES_16"
}

variable "tier" {
  description = "Machine size (db-f1-micro is the cheapest, fine for dev)"
  type        = string
  default     = "db-f1-micro"
}

variable "availability_type" {
  description = "ZONAL (single instance) or REGIONAL (HA standby in another zone, for prod)"
  type        = string
  default     = "ZONAL"

  validation {
    condition     = contains(["ZONAL", "REGIONAL"], var.availability_type)
    error_message = "availability_type must be 'ZONAL' or 'REGIONAL'."
  }
}

variable "deletion_protection" {
  description = "Blocks deleting the instance (false while developing, true for prod)"
  type        = bool
  default     = false
}

variable "private_network" {
  description = "VPC the instance gets its private IP in (use module.psa.network so it waits for the peering)"
  type        = string
}

variable "allocated_ip_range" {
  description = "Name of the PSA range the private IP is taken from (i.e: 'dev-psa-range')"
  type        = string
}

variable "kms_key_id" {
  description = "KMS key that encrypts the instance (CMEK); the Cloud SQL agent must already have encrypter rights on it"
  type        = string
}

variable "database_name" {
  description = "Name of the application database"
  type        = string
  default     = "app"
}

variable "user_name" {
  description = "Login used by the app tier"
  type        = string
  default     = "app"
}

variable "password" {
  description = "Password of the app login (from the secret module)"
  type        = string
  sensitive   = true
}
