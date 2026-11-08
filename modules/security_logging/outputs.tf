output "bucket" {
  description = "Log bucket holding the security events (Logging > Log storage in the console)"
  value       = google_logging_project_bucket_config.security.id
}

output "sink_writer_identity" {
  description = "Identity the sink writes with"
  value       = google_logging_project_sink.security.writer_identity
}
