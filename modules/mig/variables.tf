variable "name" {
  description = "Base name of the group and its VMs (i.e: 'dev-web' => dev-web-mig, dev-web-xxxx)"
  type        = string
}

variable "region" {
  description = "Region of the group"
  type        = string
}

variable "zones" {
  description = "Zones the VMs are spread over (i.e: ['us-central1-a', 'us-central1-b', 'us-central1-c'])"
  type        = list(string)
}

variable "instance_template_id" {
  description = "Template the VMs are built from (module.template.id)"
  type        = string
}

variable "port" {
  description = "Port the tier's service listens on (web 80, app 8080)"
  type        = number
}

variable "health_path" {
  description = "HTTP path the health check calls (i.e: '/' or '/health')"
  type        = string
  default     = "/"
}

variable "min_replicas" {
  description = "Minimum number of VMs, always running"
  type        = number
  default     = 1
}

variable "max_replicas" {
  description = "Maximum number of VMs the autoscaler can create"
  type        = number
  default     = 3
}

variable "cpu_target" {
  description = "Average CPU usage (0-1) above which the autoscaler adds VMs"
  type        = number
  default     = 0.6
}
