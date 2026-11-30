terraform {
  required_version = ">= 1.15.0"
  required_providers {
    helm = {
      source = "hashicorp/helm"
      version = "~> 3.2"
    }
    kubernetes = {
      source = "hashicorp/kubernetes"
      version = "~> 3.2"
    }
  }
}

provider "kubernetes" {
  config_path = "~/.kube/config"
}

provider "helm" {
  kubernetes = {
    config_path = "~/.kube/config"
  }
}

variable "namespace" {
  type = string
  default = "monitoring"
}

variable "access" {
  type = string
  sensitive = true
}

variable "secret" {
  type = string
  sensitive = true
}

variable "endpoint" {
  type = string
  description = "MinIO endpoint as fqdn:port, without scheme or path"

  validation {
    condition = can(regex(
      "^([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\\.)+[a-zA-Z]{2,63}:[0-9]{1,5}$",
      var.endpoint
    ))
    error_message = "endpoint must look like host.domain.tld:port (no https://, no path)."
  }
}

locals {
  namespace = trimspace(var.namespace)
  access = trimspace(var.access)
  secret = trimspace(var.secret)
  endpoint = trimspace(var.endpoint)
}

resource "kubernetes_secret_v1" "minio_secret" {
  metadata {
    name = "minio-secret"
    namespace = local.namespace
  }

  data = {
    MINIO_ACCESS_KEY = local.access
    MINIO_SECRET_KEY = local.secret
  }

  type = "Opaque"
}

resource "helm_release" "miniotrace" {
  name = "miniotrace"
  repository = "oci://ghcr.io/11notes/charts"
  chart = "miniotrace"
  namespace = local.namespace
  version = "0.0.1"

  wait = true
  wait_for_jobs = true

  values = [
    yamlencode({
      env = {
        endpoint = local.endpoint
      }

      serviceMonitor = {
        metricPrefix = "s3"
      }
    })
  ]
}