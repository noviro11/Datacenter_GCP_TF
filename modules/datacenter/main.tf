locals {
  # Tier name => subnet number inside var.cidr (10.2.0.0/16 + 1 => 10.2.1.0/24)
  subnets = {
    web  = 1
    app  = 2
    data = 3
  }

  # Tier name => project roles for that tier's service account
  service_accounts = {
    web = ["roles/logging.logWriter", "roles/monitoring.metricWriter"]
    app = ["roles/logging.logWriter", "roles/monitoring.metricWriter"]
  }
}

module "vpc" {
  source       = "../vpc"
  vpc_name     = "${var.env}-vpc"
  routing_mode = "REGIONAL"
}

module "subnet" {
  source   = "../subnet"
  for_each = local.subnets

  subnet_name   = "${var.env}-${each.key}-subnet"
  ip_range      = cidrsubnet(var.cidr, 8, each.value)
  subnet_region = var.region
  vpc_id        = module.vpc.id
  flow_logs     = var.flow_logs
}

module "sa" {
  source   = "../service_account"
  for_each = local.service_accounts

  account_id   = "${var.env}-${each.key}-sa"
  display_name = "${var.env} ${each.key} tier"
  roles        = each.value
  project_id   = var.project_id
}
