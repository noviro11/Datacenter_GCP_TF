terraform {
  required_providers {
    google-beta = {
      source = "hashicorp/google-beta"
    }
  }
}

// Creates (or reads) the Google-managed service agent of an API, i.e: the Cloud SQL agent that must use our KMS key
// Only exists in google-beta
resource "google_project_service_identity" "agent" {
  provider = google-beta

  project = var.project_id
  service = var.service
}
