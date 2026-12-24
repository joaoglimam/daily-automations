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
  # The variable validation already checked the file, so decoding cannot fail here.
  services = yamldecode(file(var.config_path)).services

  # { api = { port = 8080 } } becomes { api = "PORT=8080\n" }.
  # keys() returns sorted names, so the same YAML always gives the same files.
  env_files = {
    for name, settings in local.services :
    name => join("", [for key in keys(settings) : "${upper(key)}=${tostring(settings[key])}\n"])
  }
}

# One file per service: for_each keys the instances by name, so adding or removing
# a service in the YAML only touches that service's file.
resource "local_file" "env" {
  for_each = local.env_files

  filename        = "${var.output_dir}/${each.key}.env"
  file_permission = "0644"
  content         = "# Managed by Terraform from ${var.config_path}.\n${each.value}"
}
