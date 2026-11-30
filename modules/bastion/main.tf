// Jump host in the hub: admins reach it through IAP, then the environments' VMs over NCC (private IPs only)
// Same hardening as the tier VMs: no public IP, own service account, Shielded VM, OS Login, no serial console
resource "google_compute_instance" "bastion" {
  name         = var.name
  zone         = var.zone
  machine_type = var.machine_type

  boot_disk {
    initialize_params {
      image = var.source_image
      size  = 10
    }
    kms_key_self_link = var.kms_key_id // disk encrypted with our own key, like Cloud SQL
  }

  // No access_config block = no public IP
  network_interface {
    subnetwork = var.subnet_self_link
  }

  service_account {
    email  = var.service_account_email
    scopes = ["cloud-platform"] // the SA has only log/metric write rights; IAM decides, not scopes
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  metadata = {
    enable-oslogin         = "TRUE" // admins log in with their Google identity (iap_access grants roles/compute.osLogin)
    block-project-ssh-keys = "TRUE"
    serial-port-enable     = "FALSE"
  }

  can_ip_forward = false // a jump host, not a router
}
