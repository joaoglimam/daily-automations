terraform {
  required_version = ">= 1.7"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "2.9.1"
    }
  }
}

locals {
  # { web-01 = { group = "web", ... } } becomes { web = ["web-01", ...] }.
  # Terraform sorts map keys, so the same input always gives the same file.
  groups = { for name, host in var.hosts : host.group => name... }
}

resource "local_file" "inventory" {
  filename        = var.output_path
  file_permission = "0644"
  content = templatefile("${path.module}/inventory.tftpl", {
    groups = local.groups
    hosts  = var.hosts
  })
}
