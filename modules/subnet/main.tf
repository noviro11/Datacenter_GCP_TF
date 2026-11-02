resource "google_compute_subnetwork" "subnet" {
  name                     = var.subnet_name
  ip_cidr_range            = var.ip_range
  region                   = var.subnet_region
  network                  = var.vpc_id
  private_ip_google_access = true


  // We can add dynamic configurations for logging later, however right now this default is good 
  log_config {
    aggregation_interval = "INTERVAL_5_SEC"
    flow_sampling        = 1
    metadata             = "INCLUDE_ALL_METADATA"
  }
}
