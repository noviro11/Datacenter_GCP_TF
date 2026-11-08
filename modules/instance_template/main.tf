// Blueprint of one tier's VMs; the MIG creates every VM from it
resource "google_compute_instance_template" "template" {
  name_prefix  = var.name_prefix // a new template is created on every change, the MIG then rolls the VMs
  machine_type = var.machine_type
  region       = var.region

  disk {
    source_image = var.source_image
    boot         = true
    auto_delete  = true
    disk_size_gb = var.disk_size_gb
  }

  // No access_config block = no public IP; outbound internet goes through Cloud NAT
  network_interface {
    subnetwork = var.subnet_self_link
  }

  // The tier's own identity (not the default compute SA); IAM roles decide what it can do
  service_account {
    email  = var.service_account_email
    scopes = ["cloud-platform"]
  }

  // Boot only signed software, measure the boot, alert if it changes
  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  metadata = {
    enable-oslogin         = "TRUE"  // SSH users come from Google identities + IAM (iap_access), not SSH keys
    block-project-ssh-keys = "TRUE"  // ignore project-wide SSH keys
    serial-port-enable     = "FALSE" // no interactive serial console
  }

  // Installs and starts the tier's service at boot; must never contain secrets (metadata is readable by the VM's users)
  metadata_startup_script = var.startup_script

  lifecycle {
    create_before_destroy = true // the MIG must always point to an existing template
  }
}
