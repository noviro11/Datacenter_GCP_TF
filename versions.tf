terraform {
  required_version = ">= 1.6"

  backend "gcs" {
    bucket = "terraform-datacenter-511721-tfstate"
    prefix = "datacenter"
  }

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.7"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = "~> 8.7"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }
}
