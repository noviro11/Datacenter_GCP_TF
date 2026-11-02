output "email" {
  description = "Email of the service account (account_id@project-name.iam.gserviceaccount.com)"
  value       = google_service_account.service_account.email
}

output "id" {
  description = "ID of the service account"
  value       = google_service_account.service_account.id
}
