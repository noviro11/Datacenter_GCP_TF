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

output "public_dns" {
  description = "Public DNS: name servers to set at the registrar and the site address of each environment (null when public_domain is not set)"
  value = var.public_domain == null ? null : {
    name_servers = module.public_dns[0].name_servers
    sites        = { for env in keys(module.datacenter) : env => "http://${env}.${var.public_domain}" }
  }
}
