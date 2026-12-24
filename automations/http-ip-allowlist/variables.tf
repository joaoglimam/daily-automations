variable "services" {
  description = "Keys of https://api.github.com/meta to allow, for example hooks (webhooks) or actions."
  type        = list(string)
  default     = ["hooks"]

  validation {
    condition = length(var.services) > 0 && alltrue([
      for service in var.services : contains([
        "hooks", "web", "api", "git", "pages", "importer", "packages", "actions",
        "actions_macos", "codespaces", "copilot", "github_enterprise_importer",
      ], service)
    ])
    error_message = "Use one or more of: hooks, web, api, git, pages, importer, packages, actions, actions_macos, codespaces, copilot, github_enterprise_importer."
  }
}

variable "ip_version" {
  description = "Which ranges to keep: ipv4, ipv6 or both."
  type        = string
  default     = "ipv4"

  validation {
    condition     = contains(["ipv4", "ipv6", "both"], var.ip_version)
    error_message = "ip_version must be ipv4, ipv6 or both."
  }
}

variable "format" {
  description = "plain (one CIDR per line) or nginx (allow rules followed by deny all)."
  type        = string
  default     = "plain"

  validation {
    condition     = contains(["plain", "nginx"], var.format)
    error_message = "format must be plain or nginx."
  }
}

variable "output_path" {
  description = "Where to write the allowlist. A relative path starts at the folder where Terraform runs."
  type        = string
  default     = "allowlist.txt"

  validation {
    condition     = length(trimspace(var.output_path)) > 0
    error_message = "The output path must not be empty."
  }
}
