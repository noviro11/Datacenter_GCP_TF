output "instance_name" {
  description = "Name of the Cloud SQL instance (with its random suffix)"
  value       = google_sql_database_instance.instance.name
}

output "connection_name" {
  description = "project:region:instance, used by the Cloud SQL Auth Proxy (phase 2 bastion)"
  value       = google_sql_database_instance.instance.connection_name
}

output "private_ip" {
  description = "Private IP of the database, taken from the PSA range; the app tier connects to it"
  value       = google_sql_database_instance.instance.private_ip_address
}

output "user_name" {
  description = "Login used by the app tier"
  value       = google_sql_user.user.name
}

output "database_name" {
  description = "Name of the application database"
  value       = google_sql_database.database.name
}
