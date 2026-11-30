output "ip_address" {
  description = "Public IP of the site: open http://<ip> in a browser"
  value       = google_compute_global_address.ip.address
}

output "domain" {
  description = "Name on the HTTPS certificate (our domain, or <ip-with-dashes>.sslip.io)"
  value       = local.domain
}

output "https_url" {
  description = "HTTPS address of the site (works once the managed certificate is ACTIVE)"
  value       = "https://${local.domain}"
}

output "certificate_name" {
  description = "Managed certificate name, to check its status: gcloud compute ssl-certificates describe <name>"
  value       = google_compute_managed_ssl_certificate.cert.name
}
