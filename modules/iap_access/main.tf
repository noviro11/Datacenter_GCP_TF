// Lets the admins open IAP tunnels (the firewall only opens port 22 to the IAP range, this decides WHO can use it)
resource "google_iap_tunnel_iam_member" "tunnel" {
  for_each = toset(var.members)

  project = var.project_id
  role    = "roles/iap.tunnelResourceAccessor"
  member  = each.value
}

// Lets the same admins log in to the VMs once OS Login is enabled (instance template, step 25)
resource "google_project_iam_member" "os_login" {
  for_each = toset(var.members)

  project = var.project_id
  role    = "roles/compute.osLogin"
  member  = each.value
}
