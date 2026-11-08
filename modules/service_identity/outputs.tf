output "email" {
  description = "Email of the service agent (i.e: service-<number>@gcp-sa-cloud-sql.iam.gserviceaccount.com)"
  value       = google_project_service_identity.agent.email
}

output "member" {
  description = "IAM member string of the service agent (serviceAccount:<email>)"
  value       = google_project_service_identity.agent.member
}
