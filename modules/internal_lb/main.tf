// Internal passthrough load balancer (layer 4): one private IP in front of the app VMs, reachable only inside the VPC
// It keeps the caller's IP, so the existing firewall rule web-sa -> app-sa:8080 still decides who gets in

// Fixed private IP, reserved so no VM can take it; the web tier is configured with it at boot
resource "google_compute_address" "ip" {
  name         = "${var.name}-ip"
  region       = var.region
  address_type = "INTERNAL"
  subnetwork   = var.subnetwork
  address      = var.ip_address
}

resource "google_compute_region_backend_service" "backend" {
  name                  = "${var.name}-backend"
  region                = var.region
  load_balancing_scheme = "INTERNAL"
  protocol              = "TCP"
  health_checks         = [var.health_check_id] // only healthy VMs receive traffic

  backend {
    group          = var.instance_group
    balancing_mode = "CONNECTION"
  }

  log_config {
    enable = true
  }
}

resource "google_compute_forwarding_rule" "rule" {
  name                  = "${var.name}-rule"
  region                = var.region
  load_balancing_scheme = "INTERNAL"
  ip_protocol           = "TCP"
  ports                 = [tostring(var.port)]
  network               = var.network
  subnetwork            = var.subnetwork
  ip_address            = google_compute_address.ip.address
  backend_service       = google_compute_region_backend_service.backend.id
}
