// Global external Application Load Balancer: the only public entry point of the datacenter
// Chain: public IP -> forwarding rules (80 + 443) -> HTTP/HTTPS proxies -> URL map -> backend service (+ Cloud Armor) -> web VMs

resource "google_compute_global_address" "ip" {
  name = "${var.name}-ip"
}

locals {
  // Name on the certificate: our own domain if we have one, otherwise <ip-with-dashes>.sslip.io, a free public
  // name that always resolves to the IP written in it, so no DNS zone is needed to get a certificate
  domain = coalesce(var.domain, "${replace(google_compute_global_address.ip.address, ".", "-")}.sslip.io")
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

// Port 80: serves the site as before (the uptime check uses it), or only redirects to HTTPS when https_redirect is on
resource "google_compute_url_map" "http" {
  count = var.https_redirect ? 1 : 0
  name  = "${var.name}-http-redirect"

  default_url_redirect {
    https_redirect         = true
    host_redirect          = local.domain // to the certificate's name: https://<bare IP> would show a certificate warning
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

resource "google_compute_target_http_proxy" "proxy" {
  name    = "${var.name}-http-proxy"
  url_map = var.https_redirect ? google_compute_url_map.http[0].id : google_compute_url_map.url_map.id
}

resource "google_compute_global_forwarding_rule" "rule" {
  name                  = "${var.name}-rule"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_protocol           = "TCP"
  port_range            = "80"
  ip_address            = google_compute_global_address.ip.address
  target                = google_compute_target_http_proxy.proxy.id
}

// Google-managed certificate: issued and renewed by Google once the name resolves to the IP (~15-60 min after apply)
resource "google_compute_managed_ssl_certificate" "cert" {
  name = "${var.name}-cert-${substr(sha256(local.domain), 0, 6)}" // new name when the domain changes

  managed {
    domains = [local.domain]
  }

  lifecycle {
    create_before_destroy = true // the HTTPS proxy must always point to an existing certificate
  }
}

// TLS 1.2 minimum with modern ciphers only
resource "google_compute_ssl_policy" "tls" {
  name            = "${var.name}-tls"
  profile         = "MODERN"
  min_tls_version = "TLS_1_2"
}

resource "google_compute_target_https_proxy" "https" {
  name             = "${var.name}-https-proxy"
  url_map          = google_compute_url_map.url_map.id
  ssl_certificates = [google_compute_managed_ssl_certificate.cert.id]
  ssl_policy       = google_compute_ssl_policy.tls.id
}

resource "google_compute_global_forwarding_rule" "https" {
  name                  = "${var.name}-https-rule"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_protocol           = "TCP"
  port_range            = "443"
  ip_address            = google_compute_global_address.ip.address
  target                = google_compute_target_https_proxy.https.id
}
