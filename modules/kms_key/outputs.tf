output "key_id" {
  description = "ID of the crypto key, passed to Cloud SQL as its encryption key (step 24)"
  value       = google_kms_crypto_key.key.id
}

output "key_ring_id" {
  description = "ID of the key ring"
  value       = google_kms_key_ring.key_ring.id
}

// Cloud SQL must wait for this grant, otherwise it can't use the key
output "encrypter_grants" {
  description = "IDs of the encrypter IAM grants"
  value       = [for g in google_kms_crypto_key_iam_member.encrypter : g.id]
}
