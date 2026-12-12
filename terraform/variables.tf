variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "project" {
  type    = string
  default = "gitops-platform"
}

variable "instance_type" {
  description = "t3.large (8 GB) is comfortable for k3s + ArgoCD + Prometheus/Grafana. t3.medium (4 GB) is tight."
  type        = string
  default     = "t3.large"
}

variable "my_ip_cidr" {
  description = "Your public IP in CIDR form, e.g. 203.0.113.7/32. Used for SSH and the Kubernetes API."
  type        = string
}

variable "public_key_path" {
  type    = string
  default = "~/.ssh/id_ed25519.pub"
}
