output "ip_address" {
  description = "Private IP of the load balancer; the web tier calls the app tier on it"
  value       = google_compute_address.ip.address
}
