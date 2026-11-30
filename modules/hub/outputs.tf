output "vpc_self_link" {
  description = "Full API URL of the hub VPC (the NCC center spoke)"
  value       = module.vpc.self_link
}

output "bastion_range" {
  description = "CIDR of the bastion subnet; the environments allow SSH from it"
  value       = local.bastion_range
}

output "bastion" {
  description = "Bastion name, zone and private IP"
  value = {
    name       = module.bastion.name
    zone       = module.bastion.zone
    private_ip = module.bastion.private_ip
  }
}
