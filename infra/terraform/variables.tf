variable "project_id" {
  description = "Google Cloud project to build in."
  type        = string
}

variable "region" {
  description = "Region for the network. The KodeKloud playground allows US regions only."
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "A zone that has L4 GPUs."
  type        = string
  default     = "us-central1-a"
}

variable "cluster_name" {
  type    = string
  default = "inference-lab"
}

variable "cpu_machine_type" {
  description = "Always-on pool. 2 x e2-standard-2 stays under the playground's 7 vCPU limit."
  type        = string
  default     = "e2-standard-2"
}

variable "gpu_enabled" {
  description = "false in the KodeKloud playground (no GPUs). true on a project with L4 quota."
  type        = bool
  default     = false
}

variable "gpu_machine_type" {
  description = "1 x L4 (24 GB), 8 vCPU, 32 GB RAM."
  type        = string
  default     = "g2-standard-8"
}

variable "gpu_max_nodes" {
  description = "The GPU pool scales between 0 and this."
  type        = number
  default     = 1
}
