output "secret_id" {
  description = "ID of the secret (projects/<project>/secrets/<name>), what the app reads at runtime"
  value       = google_secret_manager_secret.secret.id
}

output "password" {
  description = "The generated password, for the Cloud SQL user (step 24); hidden in plan/apply output"
  value       = random_password.password.result
  sensitive   = true
}
