output "name_servers" {
  description = "Google name servers of the zone: set them at the domain registrar so the internet uses this zone"
  value       = google_dns_managed_zone.zone.name_servers
}

output "names" {
  description = "Full DNS names created (i.e: dev.example.com.)"
  value       = [for r in google_dns_record_set.records : r.name]
}
