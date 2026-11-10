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
    "dns.googleapis.com",                  # private DNS zones + public DNS zone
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
  source     = "./modules/security_logging"
  project_id = var.project_id

  depends_on = [module.project_services]
}

module "datacenter" {
  source   = "./modules/datacenter"
  for_each = var.environments

  env               = each.key
  project_id        = var.project_id
  region            = var.region
  cidr              = each.value.cidr
  flow_logs         = each.value.flow_logs
  sql_service_agent = module.sql_service_agent.member

  depends_on = [module.project_services]
}

// Public names of the sites (dev.<domain>, qa.<domain>, prod.<domain>), once per project because the domain is shared;
// only built when public_domain is set, since it needs a domain we own
module "public_dns" {
  source = "./modules/public_dns"
  count  = var.public_domain == null ? 0 : 1

  zone_name = "public-${replace(var.public_domain, ".", "-")}"
  dns_name  = "${var.public_domain}."
  records   = { for env, dc in module.datacenter : env => dc.site_ip }

  depends_on = [module.project_services]
}
