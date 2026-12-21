terraform {
  required_version = ">= 1.7"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
  }
}

# One suffix shared by every name, so resources of one deployment match.
# count turns the resource off when no suffix is wanted.
resource "random_string" "suffix" {
  count = var.suffix_length > 0 ? 1 : 0

  length  = var.suffix_length
  upper   = false
  special = false
}

locals {
  suffix = var.suffix_length > 0 ? random_string.suffix[0].result : ""

  # compact() drops the empty suffix, so no trailing hyphen is left.
  names = {
    for component in var.components :
    component => join("-", compact([var.prefix, var.environment, component, local.suffix]))
  }

  # Some resources (storage accounts, for example) allow only lowercase
  # letters and digits, 24 characters at most. Cut the start, keep the suffix.
  compact_names = {
    for component in var.components :
    component => format("%s%s",
      substr("${var.prefix}${var.environment}${component}", 0, 24 - var.suffix_length),
      local.suffix
    )
  }
}
