variable "name" {
  description = "Name of the bastion VM (i.e: 'hub-bastion')"
  type        = string
}

variable "zone" {
  description = "Zone of the VM (i.e: 'us-central1-a')"
  type        = string
}

variable "machine_type" {
  description = "VM size; a jump host needs very little"
  type        = string
  default     = "e2-micro"
}

variable "source_image" {
  description = "Boot image or image family"
  type        = string
  default     = "debian-cloud/debian-12"
}

variable "subnet_self_link" {
  description = "Subnet the bastion gets its private IP from (the hub's bastion subnet)"
  type        = string
}

variable "kms_key_id" {
  description = "KMS key that encrypts the boot disk (CMEK); the Compute Engine agent must already have encrypter rights on it"
  type        = string
}

variable "service_account_email" {
  description = "The bastion's own service account; the hub firewall targets it"
  type        = string
}
