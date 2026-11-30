output "hub_id" {
  description = "ID of the NCC hub"
  value       = google_network_connectivity_hub.hub.id
}

output "spokes" {
  description = "Spoke name by environment (plus the center)"
  value = merge(
    { center = google_network_connectivity_spoke.center.name },
    { for env, spoke in google_network_connectivity_spoke.edge : env => spoke.name },
  )
}
