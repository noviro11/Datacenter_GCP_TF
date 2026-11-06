// Key rings can never be deleted, so a fixed name would block destroy + apply; the suffix gives each apply a fresh ring
resource "random_id" "suffix" {
  byte_length = 2
}

resource "google_kms_key_ring" "key_ring" {
  name     = "${var.key_ring_name}-${random_id.suffix.hex}"
  location = var.location
}

resource "google_kms_crypto_key" "key" {
  name            = var.key_name
  key_ring        = google_kms_key_ring.key_ring.id
  purpose         = "ENCRYPT_DECRYPT"
  rotation_period = var.rotation_period
}

// Only the listed members (i.e: the Cloud SQL service agent) can encrypt/decrypt with this key
// Map with fixed keys: the agent's email is only known after apply, and for_each needs its keys at plan time
resource "google_kms_crypto_key_iam_member" "encrypter" {
  for_each = var.encrypter_members

  crypto_key_id = google_kms_crypto_key.key.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = each.value
}
