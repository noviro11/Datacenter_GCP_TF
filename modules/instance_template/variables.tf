variable "name_prefix" {
  description = "Prefix of the template name, Terraform adds a unique suffix (i.e: 'dev-web-')"
  type        = string
}

variable "region" {
  description = "Region of the template (same as the MIG)"
  type        = string
}

variable "machine_type" {
  description = "VM size (e2-micro is the cheapest, fine for dev)"
  type        = string
  default     = "e2-micro"
}

variable "source_image" {
  description = "Boot image or image family"
  type        = string
  default     = "debian-cloud/debian-12"
}

variable "disk_size_gb" {
  description = "Boot disk size in GB"
  type        = number
  default     = 10
}

variable "subnet_self_link" {
  description = "Subnet the VMs get their private IP from (i.e: module.subnet[\"web\"].self_link)"
  type        = string
}

variable "service_account_email" {
  description = "The tier's service account (i.e: dev-web-sa); the firewall targets VMs through it"
  type        = string
}

variable "startup_script" {
  description = "Script run at every boot to install and start the tier's service; no secrets"
  type        = string
}
