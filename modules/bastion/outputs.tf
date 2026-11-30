output "name" {
  description = "Name of the bastion VM: gcloud compute ssh <name> --zone <zone> --tunnel-through-iap"
  value       = google_compute_instance.bastion.name
}

output "zone" {
  description = "Zone of the bastion VM"
  value       = google_compute_instance.bastion.zone
}

output "private_ip" {
  description = "Private IP of the bastion (inside the hub's bastion subnet)"
  value       = google_compute_instance.bastion.network_interface[0].network_ip
}
