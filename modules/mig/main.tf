// Asks each VM "are you alive?" on its service port; used for auto-healing (and later by the load balancers)
// Comes from Google's ranges 130.211.0.0/22 and 35.191.0.0/16, already allowed by the firewall
resource "google_compute_health_check" "health" {
  name                = "${var.name}-health"
  check_interval_sec  = 10
  timeout_sec         = 5
  healthy_threshold   = 2
  unhealthy_threshold = 3

  http_health_check {
    port         = var.port
    request_path = var.health_path
  }
}

// Regional group: VMs spread over several zones, all built from the template
resource "google_compute_region_instance_group_manager" "mig" {
  name                      = "${var.name}-mig"
  base_instance_name        = var.name
  region                    = var.region
  distribution_policy_zones = var.zones

  version {
    instance_template = var.instance_template_id
  }

  named_port {
    name = "http"
    port = var.port
  }

  // A VM that fails the health check is deleted and recreated
  auto_healing_policies {
    health_check      = google_compute_health_check.health.id
    initial_delay_sec = 300 // time for the startup script to install the service
  }

  // New template => replace VMs one zone wave at a time, never dropping below the current count
  update_policy {
    type                  = "PROACTIVE"
    minimal_action        = "REPLACE"
    max_surge_fixed       = length(var.zones) // regional MIGs need 0 or at least one per zone
    max_unavailable_fixed = 0
  }
}

// Adds VMs when average CPU goes above the target, removes them when it drops
resource "google_compute_region_autoscaler" "autoscaler" {
  name   = "${var.name}-autoscaler"
  region = var.region
  target = google_compute_region_instance_group_manager.mig.id

  autoscaling_policy {
    min_replicas    = var.min_replicas
    max_replicas    = var.max_replicas
    cooldown_period = 120

    cpu_utilization {
      target = var.cpu_target
    }
  }
}
