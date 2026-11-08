// A deleted instance name can't be reused for ~1 week, the suffix keeps destroy + apply working
resource "random_id" "suffix" {
  byte_length = 2
}

resource "google_sql_database_instance" "instance" {
  name                = "${var.instance_name}-${random_id.suffix.hex}"
  region              = var.region
  database_version    = var.database_version
  encryption_key_name = var.kms_key_id // CMEK: data on disk and backups encrypted with our KMS key
  deletion_protection = var.deletion_protection

  settings {
    tier                        = var.tier
    edition                     = "ENTERPRISE"
    availability_type           = var.availability_type // ZONAL = one instance, REGIONAL = HA standby in another zone
    disk_type                   = "PD_SSD"
    disk_autoresize             = true
    deletion_protection_enabled = var.deletion_protection

    // No public IP: only reachable through the PSA range from inside the VPC
    ip_configuration {
      ipv4_enabled       = false
      private_network    = var.private_network
      allocated_ip_range = var.allocated_ip_range
      ssl_mode           = "ENCRYPTED_ONLY" // refuse unencrypted connections
    }

    backup_configuration {
      enabled                        = true
      start_time                     = "03:00"
      point_in_time_recovery_enabled = true
      transaction_log_retention_days = 7
    }

    // Postgres audit logging: who connected, lock waits, errors, temp files
    // Written as plain blocks (not dynamic) so security scanners like trivy can read them
    database_flags {
      name  = "log_connections"
      value = "on"
    }
    database_flags {
      name  = "log_disconnections"
      value = "on"
    }
    database_flags {
      name  = "log_checkpoints"
      value = "on"
    }
    database_flags {
      name  = "log_lock_waits"
      value = "on"
    }
    database_flags {
      name  = "log_min_messages"
      value = "warning"
    }
    database_flags {
      name  = "log_temp_files"
      value = "0"
    }
  }
}

resource "google_sql_database" "database" {
  name     = var.database_name
  instance = google_sql_database_instance.instance.name
}

// The app's login; its password comes from Secret Manager (step 23)
resource "google_sql_user" "user" {
  name            = var.user_name
  instance        = google_sql_database_instance.instance.name
  password        = var.password
  deletion_policy = "ABANDON" // Postgres refuses to drop a user that owns objects; the instance deletion removes it anyway
}
