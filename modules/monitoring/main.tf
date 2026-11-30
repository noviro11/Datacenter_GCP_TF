// Loads the public site every minute from several regions around the world
resource "google_monitoring_uptime_check_config" "site" {
  display_name = "${var.name} site"
  timeout      = "10s"
  period       = "60s"

  http_check {
    path         = "/"
    port         = var.https ? 443 : 80
    use_ssl      = var.https
    validate_ssl = var.https // an expired or wrong certificate also counts as "down"
  }

  monitored_resource {
    type = "uptime_url"
    labels = {
      project_id = var.project_id
      host       = var.host
    }
  }

  // The page must really be ours, not just any 200
  content_matchers {
    content = var.expected_content
  }

  // Google refuses to delete a check an alert policy still uses: build the new one, move the alert, then delete
  lifecycle {
    create_before_destroy = true
  }
}

// Opens an incident when the site fails the uptime check for 2 minutes in a row
resource "google_monitoring_alert_policy" "site_down" {
  display_name = "${var.name} site is down"
  combiner     = "OR"
  severity     = "CRITICAL"

  conditions {
    display_name = "Uptime check failing"
    condition_threshold {
      filter          = "metric.type=\"monitoring.googleapis.com/uptime_check/check_passed\" AND metric.label.check_id=\"${google_monitoring_uptime_check_config.site.uptime_check_id}\" AND resource.type=\"uptime_url\""
      duration        = "120s"
      comparison      = "COMPARISON_GT"
      threshold_value = 1 // more than one region reports a failure

      aggregations {
        alignment_period     = "60s"
        per_series_aligner   = "ALIGN_NEXT_OLDER"
        cross_series_reducer = "REDUCE_COUNT_FALSE"
        group_by_fields      = ["resource.label.*"]
      }
    }
  }

  notification_channels = var.notification_channels

  documentation {
    content = "The public site of ${var.name} (${var.https ? "https" : "http"}://${var.host}) failed the uptime check. Check the external load balancer, the web MIG health and Cloud Armor."
  }
}
