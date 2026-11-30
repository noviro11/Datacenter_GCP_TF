locals {
  # Tier name => subnet number inside var.cidr (10.2.0.0/16 + 1 => 10.2.1.0/24)
  subnets = {
    web = 1
    app = 2
  }

  # Tier name => project roles for that tier's service account
  service_accounts = {
    web = ["roles/logging.logWriter", "roles/monitoring.metricWriter"]
    app = ["roles/logging.logWriter", "roles/monitoring.metricWriter"]
  }

  # Google ranges used by load balancers and health checks to reach the VMs
  google_lb_ranges = ["130.211.0.0/22", "35.191.0.0/16"]

  # Google range used by IAP to open ssh tunnels to VMs without public ips
  iap_range = ["35.235.240.0/20"]

  # Range reserved for Google managed services (Cloud SQL): last /20 of var.cidr (10.2.240.0/20)
  psa_range = cidrsubnet(var.cidr, 4, 15)

  # Tier name => what its VMs run (the firewall already opens these ports to the LB health checks)
  tiers = {
    web = { port = 80, health_path = "/", startup = "web.sh" }
    app = { port = 8080, health_path = "/health", startup = "app.sh" }
  }

  # Zones the VMs are spread over
  zones = ["${var.region}-a", "${var.region}-b", "${var.region}-c"]

  # Fixed IP of the internal load balancer in the app subnet (10.2.2.250 for dev); known before anything is
  # created, so the web startup script can use it without a dependency loop
  app_lb_ip = cidrhost(cidrsubnet(var.cidr, 8, local.subnets["app"]), 250)

  # Private DNS domain of the environment (i.e: dev.internal.), resolvable only inside its VPC
  dns_domain = "${var.env}.internal."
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

module "firewall" {
  source = "../firewall"
  vpc_id = module.vpc.id

  rules = concat([
    {
      name                    = "${var.env}-allow-lb-health-web"
      source_ranges           = local.google_lb_ranges
      target_service_accounts = [module.sa["web"].email]
      ports                   = ["80"]
    },
    {
      name                    = "${var.env}-allow-lb-health-app"
      source_ranges           = local.google_lb_ranges
      target_service_accounts = [module.sa["app"].email]
      ports                   = ["8080"]
    },
    {
      name                    = "${var.env}-allow-iap-ssh"
      source_ranges           = local.iap_range
      target_service_accounts = [module.sa["web"].email, module.sa["app"].email]
      ports                   = ["22"]
      log                     = true
    },
    {
      name                    = "${var.env}-allow-web-to-app"
      source_service_accounts = [module.sa["web"].email]
      target_service_accounts = [module.sa["app"].email]
      ports                   = ["8080"]
      log                     = true
    },
    {
      name          = "${var.env}-deny-all-ingress"
      action        = "deny"
      protocol      = "all"
      priority      = 65000
      source_ranges = ["0.0.0.0/0"]
      log           = true
    },
    {
      # Cloud SQL sits behind the PSA peering, so the ingress rules above don't protect it; only the app tier
      # may talk to the database, so the web VMs are blocked on the way out
      name                    = "${var.env}-deny-web-to-db"
      direction               = "EGRESS"
      action                  = "deny"
      protocol                = "all"
      destination_ranges      = [local.psa_range]
      target_service_accounts = [module.sa["web"].email]
      log                     = true
    },
    ],
    // Phase 2: SSH from the hub's bastion over NCC (only when admin_ranges is set)
    length(var.admin_ranges) == 0 ? [] : [{
      name                    = "${var.env}-allow-bastion-ssh"
      source_ranges           = var.admin_ranges
      target_service_accounts = [module.sa["web"].email, module.sa["app"].email]
      ports                   = ["22"]
      log                     = true
    }]
  )
}

module "router_nat" {
  source        = "../router_nat"
  router_name   = "${var.env}-router"
  nat_name      = "${var.env}-nat"
  router_region = var.region
  vpc_id        = module.vpc.id

  subnet_self_links = [
    module.subnet["web"].self_link,
    module.subnet["app"].self_link,
  ]
}

module "psa" {
  source     = "../psa"
  range_name = "${var.env}-psa-range"
  ip_range   = local.psa_range
  vpc_id     = module.vpc.id
}

// Encryption key for Cloud SQL (CMEK), same region as the database; only the Cloud SQL agent can use it
module "kms" {
  source            = "../kms_key"
  key_ring_name     = "${var.env}-keyring"
  key_name          = "${var.env}-sql-key"
  location          = var.region
  encrypter_members = { sql = var.sql_service_agent }
}

// Database password: generated, stored in Secret Manager, readable by the app tier only (web never touches the DB)
module "db_password" {
  source    = "../secret"
  secret_id = "${var.env}-db-password"
  location  = var.region
  accessors = { app = "serviceAccount:${module.sa["app"].email}" }
}

// Database: private IP from the PSA range, encrypted with the KMS key, app login with the generated password
module "cloud_sql" {
  source              = "../cloud_sql"
  instance_name       = "${var.env}-sql"
  region              = var.region
  private_network     = module.psa.network // waits for the PSA peering
  allocated_ip_range  = module.psa.range_name
  kms_key_id          = module.kms.key_id
  password            = module.db_password.password
  tier                = var.sql.tier
  availability_type   = var.sql.availability_type
  deletion_protection = var.sql.deletion_protection

  depends_on = [module.kms] // the Cloud SQL agent must have its encrypter grant before the instance is created
}

// VM blueprint per tier: its subnet, its service account (firewall + IAM identity), its startup script
module "template" {
  source   = "../instance_template"
  for_each = local.tiers

  name_prefix           = "${var.env}-${each.key}-"
  region                = var.region
  subnet_self_link      = module.subnet[each.key].self_link
  service_account_email = module.sa[each.key].email
  machine_type          = var.vms.machine_type
  startup_script = templatefile("${path.module}/startup/${each.value.startup}", {
    app_lb_ip = local.app_lb_ip
    env       = var.env
    // The demo site, rendered with this environment's facts (no secrets); only web.sh uses it
    page = templatefile("${path.module}/startup/index.html", {
      env        = var.env
      region     = var.region
      cidr       = var.cidr
      web_subnet = cidrsubnet(var.cidr, 8, local.subnets["web"])
      app_subnet = cidrsubnet(var.cidr, 8, local.subnets["app"])
      psa_range  = local.psa_range
      app_lb_ip  = local.app_lb_ip
      sites      = var.sites
    })
    secret_id = module.db_password.secret_id // the secret's name only, never its value
    db_host   = "db.${trimsuffix(local.dns_domain, ".")}"
    db_name   = module.cloud_sql.database_name
    db_user   = module.cloud_sql.user_name
  })
}

// Self-healing, autoscaled group of VMs per tier
module "mig" {
  source   = "../mig"
  for_each = local.tiers

  name                 = "${var.env}-${each.key}"
  region               = var.region
  zones                = local.zones
  instance_template_id = module.template[each.key].id
  port                 = each.value.port
  health_path          = each.value.health_path
  min_replicas         = var.vms.min_replicas
  max_replicas         = var.vms.max_replicas

  depends_on = [module.router_nat] // the startup scripts download packages through NAT
}

// Step 27: private entry point of the app tier, called by the web VMs
module "internal_lb" {
  source          = "../internal_lb"
  name            = "${var.env}-app-ilb"
  region          = var.region
  network         = module.vpc.id
  subnetwork      = module.subnet["app"].self_link
  ip_address      = local.app_lb_ip
  instance_group  = module.mig["app"].instance_group
  health_check_id = module.mig["app"].health_check_id
  port            = local.tiers["app"].port
}

// Step 29: WAF + rate limiting in front of the public entry point
module "cloud_armor" {
  source = "../cloud_armor"
  name   = "${var.env}-armor"
}

// Step 30: internal names instead of hard-coded IPs (db.dev.internal, app.dev.internal), visible only in the VPC
module "dns" {
  source    = "../dns_zone"
  zone_name = "${var.env}-internal"
  dns_name  = local.dns_domain
  network   = module.vpc.id
  records = {
    db  = module.cloud_sql.private_ip
    app = local.app_lb_ip
  }
}

// Step 28: public entry point of the site, sends visitors to the web VMs; HTTPS with a Google-managed certificate
// for our domain, or <ip>.sslip.io when we have none (no DNS zone to run)
module "external_lb" {
  source             = "../external_lb"
  name               = "${var.env}-web-lb"
  instance_group     = module.mig["web"].instance_group
  health_check_id    = module.mig["web"].health_check_id
  security_policy_id = module.cloud_armor.id
  ip_address         = var.site_ip
  domain             = var.domain
  https_redirect     = var.https_redirect
}

// Step 31 (per environment): uptime check on the public site + alert when it's down
module "monitoring" {
  source     = "../monitoring"
  name       = var.env
  project_id = var.project_id
  // Once port 80 only redirects, the check must load the HTTPS name, otherwise it sees a 301 and reports "down"
  host  = var.https_redirect ? module.external_lb.domain : module.external_lb.ip_address
  https = var.https_redirect

  notification_channels = var.notification_channels
}
