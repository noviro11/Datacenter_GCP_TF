output "instance_group" {
  description = "The group of VMs, used as a backend by the load balancers (steps 27-28)"
  value       = google_compute_region_instance_group_manager.mig.instance_group
}

output "health_check_id" {
  description = "Health check, reused by the load balancer's backend service"
  value       = google_compute_health_check.health.id
}

output "name" {
  description = "Name of the group"
  value       = google_compute_region_instance_group_manager.mig.name
}
