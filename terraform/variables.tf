variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "location" {
  description = "Azure region supporting Container Apps in your subscription."
  type        = string
  default     = "germanywestcentral"
}

variable "project_name" {
  description = "Unique short prefix for project resources."
  type        = string
  default     = "suml-student-risk"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,23}$", var.project_name))
    error_message = "Use 3-24 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "container_image" {
  description = "Public GHCR application image pinned to a SHA tag or digest. Publish and test it before apply."
  type        = string
  validation {
    condition     = startswith(var.container_image, "ghcr.io/") && !endswith(var.container_image, ":latest")
    error_message = "Provide a public ghcr.io image with an immutable tag or digest, not latest."
  }
}

variable "github_repository" {
  description = "GitHub owner/repository allowed to deploy from main using OIDC."
  type        = string
  default     = "oskarklkt/SUML"
}

variable "github_owner_id" {
  description = "Immutable GitHub owner ID used in the OIDC subject."
  type        = string
  default     = "117487714"
}

variable "github_repository_id" {
  description = "Immutable GitHub repository ID used in the OIDC subject."
  type        = string
  default     = "1518732019"
}

variable "min_replicas" {
  description = "0 saves idle compute; 1 avoids cold starts for the course demonstration."
  type        = number
  default     = 0
  validation {
    condition     = contains([0, 1], var.min_replicas)
    error_message = "Use 0 or 1."
  }
}
