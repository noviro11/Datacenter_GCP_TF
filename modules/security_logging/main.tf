// Data access audit logs for Secret Manager (off by default in GCP)
resource "google_project_iam_audit_config" "secret_manager" {
  project = var.project_id
  service = "secretmanager.googleapis.com"

  // Who read the DB password, and when
  audit_log_config {
    log_type = "DATA_READ"
  }

  // Who added or changed a secret version
  audit_log_config {
    log_type = "DATA_WRITE"
  }

  // Who listed or inspected secrets and their settings
  audit_log_config {
    log_type = "ADMIN_READ"
  }
}

// A deleted log bucket's name stays reserved for 7 days, the suffix keeps destroy + apply working
resource "random_id" "suffix" {
  byte_length = 2
}

// Dedicated bucket for security events, kept longer than the default 30 days
resource "google_logging_project_bucket_config" "security" {
  project        = var.project_id
  location       = "global"
  bucket_id      = "${var.bucket_id}-${random_id.suffix.hex}"
  retention_days = var.retention_days
}

// Copies the security-relevant events of the whole project into that bucket
resource "google_logging_project_sink" "security" {
  name        = "${var.bucket_id}-sink"
  destination = "logging.googleapis.com/${google_logging_project_bucket_config.security.id}"

  filter = join(" OR ", [
    "(resource.type=\"http_load_balancer\" AND jsonPayload.enforcedSecurityPolicy.outcome=\"DENY\")", // Cloud Armor blocks
    "(logName:\"compute.googleapis.com%2Ffirewall\" AND jsonPayload.disposition=\"DENIED\")",         // firewall denies
    "protoPayload.serviceName=\"iap.googleapis.com\"",                                                // IAP / SSH access
    "protoPayload.serviceName=\"secretmanager.googleapis.com\"",                                      // secret reads and changes
    "protoPayload.methodName:\"SetIamPolicy\"",                                                       // permission changes
  ])

  unique_writer_identity = true
}

// Alert when anyone other than an app tier service account reads a secret (i.e: a person, or a web VM)
// Note: Terraform itself reads the secret on every plan/apply, so those runs trigger it too
resource "google_monitoring_alert_policy" "secret_read" {
  display_name = "Secret read by someone other than the app tier"
  combiner     = "OR"
  severity     = "WARNING"

  conditions {
    display_name = "AccessSecretVersion by a non-app identity"
    condition_matched_log {
      filter = "protoPayload.serviceName=\"secretmanager.googleapis.com\" AND protoPayload.methodName:\"AccessSecretVersion\" AND NOT protoPayload.authenticationInfo.principalEmail:\"-app-sa@\""
    }
  }

  alert_strategy {
    notification_rate_limit {
      period = "300s" // at most one notification every 5 minutes
    }
  }

  notification_channels = var.notification_channels

  depends_on = [google_project_iam_audit_config.secret_manager]
}
