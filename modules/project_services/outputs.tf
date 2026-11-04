output "services" {
  description = "The APIs enabled in this module"
  value       = [for s in google_project_service.services : s.service]
}
