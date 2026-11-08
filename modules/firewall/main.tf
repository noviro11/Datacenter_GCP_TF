resource "google_compute_firewall" "rules" {
  for_each = { for rule in var.rules : rule.name => rule }

  name      = each.value.name
  network   = var.vpc_id
  direction = each.value.direction
  priority  = each.value.priority

  // EGRESS rules match on where traffic goes; target_service_accounts then means "traffic leaving these VMs"
  destination_ranges = each.value.destination_ranges

  source_ranges           = each.value.source_ranges
  source_service_accounts = each.value.source_service_accounts
  target_service_accounts = each.value.target_service_accounts

  dynamic "allow" {
    for_each = each.value.action == "allow" ? [1] : []
    content {
      protocol = each.value.protocol
      ports    = each.value.ports
    }
  }

  dynamic "deny" {
    for_each = each.value.action == "deny" ? [1] : []
    content {
      protocol = each.value.protocol
      ports    = each.value.ports
    }
  }

  dynamic "log_config" {
    for_each = each.value.log ? [1] : []
    content {
      metadata = "INCLUDE_ALL_METADATA"
    }
  }
}
