project_id = "terraform-datacenter-511721"
region     = "us-central1"

# Who can SSH to the VMs through IAP; prefer a group over individual users
ssh_admins = [
  "user:benjaminbelloeil03@gmail.com",
  # "group:datacenter-admins@example.com",
]

# Who gets an email when an alert fires (site down, unexpected secret read); empty = incidents only in the console
alert_emails = [
  # "datacenter-admins@example.com",
]

# Phase 2: hub VPC with the admins' bastion, every environment attached through NCC (star: dev and prod never talk).
# Must not overlap any environment cidr.
hub = {
  cidr = "10.0.0.0/16"
}

environments = {
  dev = {
    cidr = "10.2.0.0/16"
    flow_logs = {
      sampling = 1
      interval = "INTERVAL_5_MIN"
      metadata = "INCLUDE_ALL_METADATA"
    }
    https_redirect = true # certificate ACTIVE since 2026-11-29: port 80 now only redirects to HTTPS
  }

  qa = {
    cidr = "10.3.0.0/16"
    flow_logs = {
      sampling = 1
      interval = "INTERVAL_5_MIN"
      metadata = "INCLUDE_ALL_METADATA"
    }
    https_redirect = true # certificate ACTIVE since 2026-11-29
  }

  prod = {
    cidr = "10.1.0.0/16"
    flow_logs = {
      sampling = 1
      interval = "INTERVAL_5_SEC"
      metadata = "INCLUDE_ALL_METADATA"
    }
    # Stricter than dev: HA database that can't be deleted by mistake, bigger VMs, 2 VMs minimum
    sql = {
      tier                = "db-custom-1-3840"
      availability_type   = "REGIONAL"
      deletion_protection = true
    }
    vms = {
      machine_type = "e2-small"
      min_replicas = 2
      max_replicas = 5
    }
    # domain = "www.example.com" # own domain for HTTPS (A record -> the LB IP); unset = <ip>.sslip.io
    https_redirect = true # certificate ACTIVE since 2026-11-29
  }
}
