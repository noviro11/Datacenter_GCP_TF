// Network Connectivity Center in STAR topology: the hub VPC is the center, each environment an edge.
// Edges only exchange routes with the center, so dev can never reach prod (a mesh would connect them).
resource "google_network_connectivity_hub" "hub" {
  name            = var.name
  description     = "Hub VPC (bastion) at the center, one edge spoke per environment"
  preset_topology = "STAR"
}

// STAR hubs come with two groups, "center" and "edge"
locals {
  group = {
    center = "${google_network_connectivity_hub.hub.id}/groups/center"
    edge   = "${google_network_connectivity_hub.hub.id}/groups/edge"
  }
}

resource "google_network_connectivity_spoke" "center" {
  name     = "${var.name}-center"
  location = "global"
  hub      = google_network_connectivity_hub.hub.id
  group    = local.group.center

  linked_vpc_network {
    uri = var.center_vpc
  }
}

resource "google_network_connectivity_spoke" "edge" {
  for_each = var.edge_vpcs

  name     = "${var.name}-${each.key}"
  location = "global"
  hub      = google_network_connectivity_hub.hub.id
  group    = local.group.edge

  // Only the subnets (web, app) are shared. The PSA range (Cloud SQL) is a peering, which a VPC spoke never
  // exports, so the bastion can't reach any database: only each environment's own app tier talks to it
  linked_vpc_network {
    uri = each.value
  }

  depends_on = [google_network_connectivity_spoke.center]
}
