output "id" {
  description = "ID of the VPC (projects/<project>/global/networks/<name>)"
  value       = google_compute_network.vpc.id
}

output "name" {
  description = "Name of the VPC"
  value       = google_compute_network.vpc.name
}

output "self_link" {
  description = "Full API URL of the VPC"
  value       = google_compute_network.vpc.self_link
}
