// Global external Application Load Balancer: the only public entry point of the datacenter
// Chain: public IP -> forwarding rule (port 80) -> HTTP proxy -> URL map -> backend service (+ Cloud Armor) -> web VMs

resource "google_compute_global_address" "ip" {
  name = "${var.name}-ip"
}

resource "google_compute_backend_service" "backend" {
  name                  = "${var.name}-backend"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  protocol              = "HTTP"
  port_name             = "http" // the MIG's named port (80 for web)
  health_checks         = [var.health_check_id]
  security_policy       = var.security_policy_id // Cloud Armor checks every request before it reaches a VM

  backend {
    group           = var.instance_group
    balancing_mode  = "UTILIZATION"
    capacity_scaler = 1
  }

  // Request logs (client IP, URL, status, Cloud Armor decision) for audits
  log_config {
    enable      = true
    sample_rate = 1
  }
}

resource "google_compute_url_map" "url_map" {
  name            = "${var.name}-url-map"
  default_service = google_compute_backend_service.backend.id
}

// HTTP only for now: HTTPS needs a domain name for the certificate
resource "google_compute_target_http_proxy" "proxy" {
  name    = "${var.name}-http-proxy"
  url_map = google_compute_url_map.url_map.id
}

resource "google_compute_global_forwarding_rule" "rule" {
  name                  = "${var.name}-rule"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_protocol           = "TCP"
  port_range            = "80"
  ip_address            = google_compute_global_address.ip.address
  target                = google_compute_target_http_proxy.proxy.id
}
