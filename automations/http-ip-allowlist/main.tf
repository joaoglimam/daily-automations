terraform {
  required_version = ">= 1.7"

  required_providers {
    http = {
      source  = "hashicorp/http"
      version = "3.6.3"
    }
    local = {
      source  = "hashicorp/local"
      version = "2.9.1"
    }
  }
}

# Read on every plan, so the file follows GitHub when the published ranges change.
data "http" "meta" {
  url = "https://api.github.com/meta"
  request_headers = {
    Accept = "application/vnd.github+json"
  }

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "https://api.github.com/meta answered HTTP ${self.status_code}, not 200."
    }
  }
}

locals {
  meta = jsondecode(data.http.meta.response_body)

  # Several services share ranges, so merge them, drop duplicates and sort for a stable file.
  all_ranges = sort(distinct(flatten([for service in var.services : lookup(local.meta, service, [])])))
  ranges = [
    for range in local.all_ranges : range
    if var.ip_version == "both" || (var.ip_version == "ipv6") == strcontains(range, ":")
  ]

  ip_label = { ipv4 = "IPv4", ipv6 = "IPv6", both = "IPv4 and IPv6" }[var.ip_version]
  header   = "# GitHub ${join(", ", var.services)} ${local.ip_label} ranges from https://api.github.com/meta. Managed by Terraform."
  lines    = var.format == "nginx" ? concat([for range in local.ranges : "allow ${range};"], ["deny all;"]) : local.ranges
}

resource "local_file" "allowlist" {
  filename        = var.output_path
  file_permission = "0644"
  content         = "${local.header}\n${join("\n", local.lines)}\n"

  lifecycle {
    # An empty allowlist with "deny all" would block everything: refuse to write it.
    precondition {
      condition     = length(local.ranges) > 0
      error_message = "GitHub publishes no ${local.ip_label} ranges for ${join(", ", var.services)}."
    }
  }
}
