output "cluster_name" {
  value = google_container_cluster.lab.name
}

output "zone" {
  value = var.zone
}

output "get_credentials" {
  description = "Run this to point kubectl at the cluster."
  value       = "gcloud container clusters get-credentials ${google_container_cluster.lab.name} --zone ${var.zone} --project ${var.project_id}"
}

output "gpu_pool" {
  value = var.gpu_enabled ? "l4-spot (0 to ${var.gpu_max_nodes} nodes)" : "off (gpu_enabled = false)"
}
