variable "key_ring_name" {
  description = "Prefix of the key ring name, a random suffix is added (i.e: 'dev-keyring' => 'dev-keyring-1a2b')"
  type        = string
}

variable "key_name" {
  description = "Name of the crypto key (i.e: 'dev-sql-key')"
  type        = string
}

variable "location" {
  description = "Region of the key ring; must match the region of the resources it encrypts (Cloud SQL)"
  type        = string
}

variable "rotation_period" {
  description = "How often a new key version is created, in seconds (default 90 days)"
  type        = string
  default     = "7776000s"
}

variable "encrypter_members" {
  description = "Who can encrypt/decrypt with the key, label => member (i.e: { sql = 'serviceAccount:service-123@gcp-sa-cloud-sql.iam.gserviceaccount.com' })"
  type        = map(string)
  default     = {}
}
