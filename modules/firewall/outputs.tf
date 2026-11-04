output "ids" {
  description = "Firewall rule IDs by rule name"
  value       = { for name, rule in google_compute_firewall.rules : name => rule.id }
}
