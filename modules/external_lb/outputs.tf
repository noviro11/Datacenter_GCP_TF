output "ip_address" {
  description = "Public IP of the site: open http://<ip> in a browser"
  value       = google_compute_global_address.ip.address
}
