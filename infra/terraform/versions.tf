terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }

  # On your own project, keep state in a bucket (see infra/README.md).
  # backend "gcs" {
  #   bucket = "<project-id>-tfstate"
  #   prefix = "inference-lab"
  # }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
