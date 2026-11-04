output "datacenters" {
  description = "Per environment: VPC name, subnets and service account emails"
  value = {
    for env, dc in module.datacenter : env => {
      vpc_name         = dc.vpc_name
      subnets          = dc.subnets
      service_accounts = dc.service_accounts
    }
  }
}
