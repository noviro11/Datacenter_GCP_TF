resource "google_compute_subnetwork" "subnet" {
  name                     = var.subnet_name
  ip_cidr_range            = var.ip_range
  region                   = var.subnet_region
  network                  = var.vpc_id
  private_ip_google_access = true


  dynamic "log_config" {
    for_each = var.flow_logs == null ? [] : [var.flow_logs]

    content {
      aggregation_interval = log_config.value.interval
      flow_sampling        = log_config.value.sampling
      metadata             = log_config.value.metadata
    }
  }
}
