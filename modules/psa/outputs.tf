output "network" {
  description = "VPC ID read from the PSA connection; using it makes resources wait for the peering"
  value       = google_service_networking_connection.psa.network
}

output "range_name" {
  description = "Name of the reserved range, so Cloud SQL takes its IP from this exact range"
  value       = google_compute_global_address.psa_range.name
}

output "ip_range" {
  description = "CIDR ipv4 range reserved for Google services"
  value       = "${google_compute_global_address.psa_range.address}/${google_compute_global_address.psa_range.prefix_length}"
}
