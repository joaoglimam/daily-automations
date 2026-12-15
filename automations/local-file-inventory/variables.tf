variable "hosts" {
  description = "Hosts to write to the inventory, keyed by host name."
  type = map(object({
    address = string
    group   = string
  }))

  validation {
    condition     = length(var.hosts) > 0
    error_message = "Define at least one host."
  }

  validation {
    condition     = alltrue([for name in keys(var.hosts) : can(regex("^[a-z0-9]([a-z0-9-]*[a-z0-9])?$", name))])
    error_message = "Host names can only have lowercase letters, digits and hyphens, and cannot start or end with a hyphen."
  }

  validation {
    # cidrnetmask only accepts IPv4, so it also rejects IPv6 and host names.
    condition     = alltrue([for host in values(var.hosts) : can(cidrnetmask("${host.address}/32"))])
    error_message = "Every address must be a valid IPv4 address, for example 192.0.2.10."
  }

  validation {
    condition     = length(distinct(values(var.hosts)[*].address)) == length(var.hosts)
    error_message = "Two hosts cannot have the same address."
  }

  validation {
    condition = alltrue([
      for host in values(var.hosts) :
      can(regex("^[a-z][a-z0-9_]*$", host.group)) && !contains(["all", "ungrouped"], host.group)
    ])
    error_message = "Group names must start with a letter, use only lowercase letters, digits and underscores, and cannot be \"all\" or \"ungrouped\" (reserved by Ansible)."
  }
}

variable "output_path" {
  description = "Where to write the inventory file. A relative path starts at the folder where Terraform runs."
  type        = string
  default     = "inventory.ini"

  validation {
    condition     = length(trimspace(var.output_path)) > 0
    error_message = "The output path must not be empty."
  }
}
