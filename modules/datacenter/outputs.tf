output "vpc_id" {
  description = "ID of the environment's VPC"
  value       = module.vpc.id
}

output "vpc_name" {
  description = "Name of the environment's VPC"
  value       = module.vpc.name
}

output "subnets" {
  description = "Subnets by tier: id, name and CIDR ipv4 range"
  value = {
    for tier, subnet in module.subnet : tier => {
      id            = subnet.id
      name          = subnet.name
      ip_cidr_range = subnet.ip_cidr_range
    }
  }
}

output "service_accounts" {
  description = "Service account email by tier"
  value       = { for tier, sa in module.sa : tier => sa.email }
}

output "kms_key_id" {
  description = "ID of the KMS key that encrypts the environment's Cloud SQL"
  value       = module.kms.key_id
}

output "db_password_secret_id" {
  description = "Secret Manager ID of the database password (the ID, never the value)"
  value       = module.db_password.secret_id
}

output "sql" {
  description = "Cloud SQL instance name, connection name (for the Auth Proxy) and private IP"
  value = {
    instance_name   = module.cloud_sql.instance_name
    connection_name = module.cloud_sql.connection_name
    private_ip      = module.cloud_sql.private_ip
  }
}

output "instance_groups" {
  description = "VM group per tier, used as backends by the load balancers (steps 27-28)"
  value       = { for tier, mig in module.mig : tier => mig.instance_group }
}

output "site_ip" {
  description = "Public IP of the external load balancer"
  value       = module.external_lb.ip_address
}

output "https_url" {
  description = "HTTPS address of the site (works once the managed certificate is ACTIVE)"
  value       = module.external_lb.https_url
}

output "certificate_name" {
  description = "Managed certificate of the site; status: gcloud compute ssl-certificates describe <name> --global"
  value       = module.external_lb.certificate_name
}

output "site_url" {
  description = "Public address of the site (external load balancer)"
  value       = "http://${module.external_lb.ip_address}"
}

output "app_lb_ip" {
  description = "Private IP of the internal load balancer in front of the app tier"
  value       = module.internal_lb.ip_address
}

output "psa_range" {
  description = "CIDR ipv4 range reserved for Google managed services (Cloud SQL)"
  value       = module.psa.ip_range
}

output "vpc_self_link" {
  description = "Full API URL of the environment's VPC (its NCC edge spoke)"
  value       = module.vpc.self_link
}
