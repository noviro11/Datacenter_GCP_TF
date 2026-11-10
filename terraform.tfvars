project_id = "terraform-datacenter-511721"
region     = "us-central1"

# Who can SSH to the VMs through IAP; prefer a group over individual users
ssh_admins = [
  "user:benjaminbelloeil03@gmail.com",
  # "group:datacenter-admins@example.com",
]

# Domain we own for the public site names (dev.<domain>, qa.<domain>, prod.<domain>); unset = no public DNS zone.
# After apply, set the name servers from `terraform output public_dns` at the registrar.
# public_domain = "datacenter.example.com"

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
  qa = {
    cidr = "10.3.0.0/16"
    flow_logs = {
      sampling = 1
      interval = "INTERVAL_5_MIN"
      metadata = "INCLUDE_ALL_METADATA"
    }
  }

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
