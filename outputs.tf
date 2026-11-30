output "datacenters" {
  description = "Per environment: VPC, subnets, service accounts, PSA range, KMS key, secret, Cloud SQL, site URLs (HTTP + HTTPS) and internal LB IP"
  value = {
    for env, dc in module.datacenter : env => {
      vpc_name         = dc.vpc_name
      subnets          = dc.subnets
      service_accounts = dc.service_accounts
      psa_range        = dc.psa_range
      kms_key_id       = dc.kms_key_id
      db_password      = dc.db_password_secret_id
      sql              = dc.sql
      site_url         = dc.site_url
      https_url        = dc.https_url
      certificate      = dc.certificate_name
      app_lb_ip        = dc.app_lb_ip
    }
  }
}

output "hub" {
  description = "Phase 2: bastion to SSH into (gcloud compute ssh <name> --zone <zone> --tunnel-through-iap) and NCC spokes (null when hub is not set)"
  value = var.hub == null ? null : {
    bastion = module.hub[0].bastion
    spokes  = module.ncc[0].spokes
  }
}
