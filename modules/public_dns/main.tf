// Public DNS zone: names anyone on the internet can resolve (i.e: dev.example.com -> external load balancer)
// The private zone of each environment (dns_zone module) stays separate and invisible from the internet
resource "google_dns_managed_zone" "zone" {
  name        = var.zone_name
  dns_name    = var.dns_name
  description = "Public names of the datacenter sites (${var.dns_name})"
  visibility  = "public"

  // Signs the answers so resolvers can detect forged ones (also needs the DS record at the registrar)
  dnssec_config {
    state = "on"
  }
}

// One A record per name, i.e: dev.example.com -> public IP of dev's external load balancer
resource "google_dns_record_set" "records" {
  for_each = var.records

  managed_zone = google_dns_managed_zone.zone.name
  name         = "${each.key}.${var.dns_name}"
  type         = "A"
  ttl          = 300
  rrdatas      = [each.value]
}
