output "id" {
  description = "ID of the security policy, attached to the external load balancer's backend"
  value       = google_compute_security_policy.policy.id
}
