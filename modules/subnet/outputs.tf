output "id" {
  description = "ID of the subnet"
  value       = google_compute_subnetwork.subnet.id
}

output "name" {
  description = "Name of the subnet"
  value       = google_compute_subnetwork.subnet.name
}

output "self_link" {
  description = "Full API URL of the subnet"
  value       = google_compute_subnetwork.subnet.self_link
}

output "ip_cidr_range" {
  description = "CIDR ipv4 range of the subnet"
  value       = google_compute_subnetwork.subnet.ip_cidr_range
}
