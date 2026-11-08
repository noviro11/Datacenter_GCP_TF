// Private DNS zone: names only resolvable from inside the VPC (invisible from the internet)
resource "google_dns_managed_zone" "zone" {
  name        = var.zone_name
  dns_name    = var.dns_name
  description = "Internal names of the ${var.dns_name} datacenter"
  visibility  = "private"

  private_visibility_config {
    networks {
      network_url = var.network
    }
  }
}

// One A record per name, i.e: db.dev.internal -> Cloud SQL private IP
resource "google_dns_record_set" "records" {
  for_each = var.records

  managed_zone = google_dns_managed_zone.zone.name
  name         = "${each.key}.${var.dns_name}"
  type         = "A"
  ttl          = 300
  rrdatas      = [each.value]
}
