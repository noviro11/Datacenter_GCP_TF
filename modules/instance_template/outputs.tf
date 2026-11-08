output "id" {
  description = "ID of the template, given to the MIG"
  value       = google_compute_instance_template.template.id
}

output "name" {
  description = "Name of the template (prefix + unique suffix)"
  value       = google_compute_instance_template.template.name
}
