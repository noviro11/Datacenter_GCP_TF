project_id = "terraform-datacenter-511721"
region     = "us-central1"

# Who can SSH to the VMs through IAP; prefer a group over individual users
ssh_admins = [
  "user:benjaminbelloeil03@gmail.com",
  # "group:datacenter-admins@example.com",
]

environments = {
  dev = {
    cidr = "10.2.0.0/16"
    flow_logs = {
      sampling = 1
      interval = "INTERVAL_5_MIN"
      metadata = "INCLUDE_ALL_METADATA"
    }
  }

  /*
  prod = {
    cidr = "10.1.0.0/16"
    flow_logs = {
      sampling = 1
      interval = "INTERVAL_5_SEC"
      metadata = "INCLUDE_ALL_METADATA"
    }
  }
  */
}
