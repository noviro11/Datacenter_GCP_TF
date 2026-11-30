provider "google" {
  project = var.project_id
  region  = var.region
}

provider "google-beta" {
  project = var.project_id
  region  = var.region
}

module "project_services" {
  source     = "./modules/project_services"
  project_id = var.project_id

  services = [
    "cloudresourcemanager.googleapis.com", # project-level IAM grants (service_account module)
    "iam.googleapis.com",                  # service accounts
    "compute.googleapis.com",              # VPC, subnets, firewall, VMs, load balancers, NAT
    "servicenetworking.googleapis.com",    # private connection for Cloud SQL (PSA)
    "sqladmin.googleapis.com",             # Cloud SQL
    "secretmanager.googleapis.com",        # DB password secret
    "cloudkms.googleapis.com",             # encryption keys (CMEK)
    "dns.googleapis.com",                  # private DNS zones
    "iap.googleapis.com",                  # SSH through IAP
    "logging.googleapis.com",              # log sink
    "monitoring.googleapis.com",           # uptime checks, alerts
    "networkconnectivity.googleapis.com",  # NCC hub and spokes (Phase 2)
  ]
}

// Project-level like project_services: IAM grants are per project, a per-environment copy would fight over the same grants
module "iap_access" {
  source     = "./modules/iap_access"
  project_id = var.project_id
  members    = var.ssh_admins

  depends_on = [module.project_services]
}

// Google's Cloud SQL agent, once per project: every environment's KMS key lets it encrypt the database
module "sql_service_agent" {
  source     = "./modules/service_identity"
  project_id = var.project_id
  service    = "sqladmin.googleapis.com"

  depends_on = [module.project_services]
}

// Step 31 (project-wide): secret read audit logs, security log bucket + sink, alert on unexpected secret reads
module "security_logging" {
  source                = "./modules/security_logging"
  project_id            = var.project_id
  notification_channels = local.notification_channels

  depends_on = [module.project_services]
}

// Who gets an email when an alert fires (site down, unexpected secret read); one channel per address
resource "google_monitoring_notification_channel" "email" {
  for_each = toset(var.alert_emails)

  display_name = "Datacenter alerts: ${each.key}"
  type         = "email"
  labels       = { email_address = each.key }

  depends_on = [module.project_services]
}

locals {
  notification_channels = [for channel in google_monitoring_notification_channel.email : channel.id]

  // Bastion subnet of the hub (first /24 of hub.cidr), allowed to SSH to every environment's VMs over NCC
  admin_ranges = var.hub == null ? [] : [cidrsubnet(var.hub.cidr, 8, 1)]
}

// Public IP of each environment's site, reserved here (not inside the datacenter module) so every environment's demo
// page can link to the others without a dependency loop
resource "google_compute_global_address" "site" {
  for_each = var.environments
  name     = "${each.key}-web-lb-ip"

  depends_on = [module.project_services]
}

// The IPs used to live in modules/external_lb: moved, not recreated, so the addresses and certificates stay the same
moved {
  from = module.datacenter["dev"].module.external_lb.google_compute_global_address.ip
  to   = google_compute_global_address.site["dev"]
}

moved {
  from = module.datacenter["qa"].module.external_lb.google_compute_global_address.ip
  to   = google_compute_global_address.site["qa"]
}

moved {
  from = module.datacenter["prod"].module.external_lb.google_compute_global_address.ip
  to   = google_compute_global_address.site["prod"]
}

locals {
  // What each demo page shows about every environment (switcher + comparison); public facts only
  sites = {
    for env, cfg in var.environments : env => {
      url  = "https://${coalesce(cfg.domain, "${replace(google_compute_global_address.site[env].address, ".", "-")}.sslip.io")}"
      cidr = cfg.cidr
      vms  = cfg.vms
      sql  = cfg.sql
    }
  }
}

module "datacenter" {
  source   = "./modules/datacenter"
  for_each = var.environments

  env                   = each.key
  project_id            = var.project_id
  region                = var.region
  cidr                  = each.value.cidr
  flow_logs             = each.value.flow_logs
  sql_service_agent     = module.sql_service_agent.member
  domain                = each.value.domain
  https_redirect        = each.value.https_redirect
  sql                   = each.value.sql
  vms                   = each.value.vms
  admin_ranges          = local.admin_ranges
  site_ip               = google_compute_global_address.site[each.key].address
  sites                 = local.sites
  notification_channels = local.notification_channels

  depends_on = [module.project_services]
}

// Phase 2: hub VPC with the admins' bastion (only when hub is set in terraform.tfvars)
module "hub" {
  source = "./modules/hub"
  count  = var.hub == null ? 0 : 1

  project_id = var.project_id
  region     = var.region
  cidr       = var.hub.cidr
  flow_logs  = var.hub.flow_logs

  depends_on = [module.project_services]
}

// Phase 2: NCC star, hub VPC at the center and every environment as an edge (edges can't reach each other)
module "ncc" {
  source = "./modules/ncc"
  count  = var.hub == null ? 0 : 1

  name       = "datacenter-hub"
  center_vpc = module.hub[0].vpc_self_link
  edge_vpcs  = { for env, dc in module.datacenter : env => dc.vpc_self_link }
}
