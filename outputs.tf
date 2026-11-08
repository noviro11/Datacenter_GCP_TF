output "datacenters" {
  description = "Per environment: VPC name, subnets, service account emails and psa range"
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
      app_lb_ip        = dc.app_lb_ip
    }
  }
}
