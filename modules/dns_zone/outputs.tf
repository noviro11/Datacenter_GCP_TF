output "names" {
  description = "Full DNS names created (i.e: db.dev.internal.)"
  value       = [for r in google_dns_record_set.records : r.name]
}
