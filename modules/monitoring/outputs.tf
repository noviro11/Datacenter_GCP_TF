output "uptime_check_id" {
  description = "ID of the site's uptime check"
  value       = google_monitoring_uptime_check_config.site.uptime_check_id
}
