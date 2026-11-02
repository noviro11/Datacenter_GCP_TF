project_id = "terraform-datacenter-511721"
region     = "us-central1"

environments = {
  dev = {
    cidr = "10.2.0.0/16"
    flow_logs = {
      sampling = 1
      interval = "INTERVAL_5_MIN"
      metadata = "INCLUDE_ALL_METADATA"
    }
  }

  # Phase 2: uncomment to deploy prod
  # prod = {
  #   cidr = "10.1.0.0/16"
  #   flow_logs = {
  #     sampling = 1
  #     interval = "INTERVAL_5_SEC"
  #     metadata = "INCLUDE_ALL_METADATA"
  #   }
  # }
}
