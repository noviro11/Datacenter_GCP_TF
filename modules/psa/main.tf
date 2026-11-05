resource "google_compute_global_address" "psa_range" {
  name          = var.range_name
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  address       = split("/", var.ip_range)[0]
  prefix_length = tonumber(split("/", var.ip_range)[1])
  network       = var.vpc_id
}

resource "google_service_networking_connection" "psa" {
  network                 = var.vpc_id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.psa_range.name] // Cloud SQL service
  deletion_policy         = "ABANDON"
}
