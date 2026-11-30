// Phase 2 hub: a small shared VPC with only the admins' bastion; every environment is attached to it through NCC
// Built from the same blocks as an environment (vpc, subnet, service_account, firewall)
locals {
  bastion_range = cidrsubnet(var.cidr, 8, 1) // 10.0.1.0/24 for 10.0.0.0/16
  iap_range     = ["35.235.240.0/20"]
}

module "vpc" {
  source       = "../vpc"
  vpc_name     = "hub-vpc"
  routing_mode = "REGIONAL"
}

module "subnet" {
  source        = "../subnet"
  subnet_name   = "hub-bastion-subnet"
  ip_range      = local.bastion_range
  subnet_region = var.region
  vpc_id        = module.vpc.id
  flow_logs     = var.flow_logs
}

module "sa" {
  source       = "../service_account"
  account_id   = "hub-bastion-sa"
  display_name = "hub bastion"
  roles        = ["roles/logging.logWriter", "roles/monitoring.metricWriter"]
  project_id   = var.project_id
}

module "firewall" {
  source = "../firewall"
  vpc_id = module.vpc.id

  rules = [
    {
      name                    = "hub-allow-iap-ssh"
      source_ranges           = local.iap_range
      target_service_accounts = [module.sa.email]
      ports                   = ["22"]
      log                     = true
    },
    {
      name          = "hub-deny-all-ingress"
      action        = "deny"
      protocol      = "all"
      priority      = 65000
      source_ranges = ["0.0.0.0/0"]
      log           = true
    },
  ]
}

data "google_project" "project" {
  project_id = var.project_id
}

// Encryption key for the bastion's disk (CMEK); only Google's Compute Engine agent can use it
module "kms" {
  source            = "../kms_key"
  key_ring_name     = "hub-keyring"
  key_name          = "hub-disk-key"
  location          = var.region
  encrypter_members = { compute = "serviceAccount:service-${data.google_project.project.number}@compute-system.iam.gserviceaccount.com" }
}

module "bastion" {
  source                = "../bastion"
  name                  = "hub-bastion"
  zone                  = "${var.region}-a"
  subnet_self_link      = module.subnet.self_link
  service_account_email = module.sa.email
  kms_key_id            = module.kms.key_id

  depends_on = [module.kms] // the Compute Engine agent must have its encrypter grant before the disk is created
}
