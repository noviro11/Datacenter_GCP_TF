variable "env" {
  description = "Environment name (i.e: 'dev', 'prod' or 'qa'), set as prefix for every resource name inside the environment (i.e: 'dev-vpc', 'prod-vpc', etc.)"
  type        = string
}

variable "project_id" {
  description = "GCP project where the environment is deployed"
  type        = string
}

variable "region" {
  description = "GCP region for all regional resources (subnets, VMs, Cloud SQL, load balancers)"
  type        = string
}

variable "cidr" {
  description = "CIDR ipv4 range for the whole environment (i.e: 10.2.0.0/16), split into one /24 later per subnet"
  type        = string
}

variable "sql_service_agent" {
  description = "IAM member of Google's Cloud SQL agent (serviceAccount:service-<number>@gcp-sa-cloud-sql...), allowed to use the KMS key"
  type        = string
}

variable "flow_logs" {
  description = "VPC flow logs settings for the subnets; null disables flow logs"
  type = object({
    sampling = number
    interval = string
    metadata = string
  })
  default = null
}
