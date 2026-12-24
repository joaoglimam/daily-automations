variable "vpc_cidr" {
  description = "IPv4 range to split, for example 10.20.0.0/16."
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && !strcontains(var.vpc_cidr, ":")
    error_message = "vpc_cidr must be an IPv4 CIDR block, for example 10.20.0.0/16."
  }

  validation {
    # cidrsubnet with 0 new bits returns the network address, so this rejects 10.20.5.0/16.
    condition     = try(cidrsubnet(var.vpc_cidr, 0, 0) == var.vpc_cidr, false)
    error_message = "vpc_cidr must start at its network address (10.20.0.0/16, not 10.20.5.0/16)."
  }
}

variable "zones" {
  description = "Availability zones. Each tier gets one subnet per zone."
  type        = list(string)

  validation {
    condition     = length(var.zones) > 0 && length(distinct(var.zones)) == length(var.zones)
    error_message = "List at least one zone, each zone once."
  }
}

variable "tiers" {
  description = "Subnet tiers, in order. Add new tiers at the end: that keeps the existing CIDRs."
  type        = list(string)
  default     = ["public", "private"]

  validation {
    condition = length(var.tiers) > 0 && length(distinct(var.tiers)) == length(var.tiers) && alltrue([
      for tier in var.tiers : can(regex("^[a-z][a-z0-9-]*$", tier))
    ])
    error_message = "List at least one tier, each once, in lowercase letters, digits and hyphens."
  }
}

variable "newbits" {
  description = "Bits added to the VPC prefix for each subnet: 4 turns a /16 into /20 subnets."
  type        = number
  default     = 4

  validation {
    condition     = var.newbits >= 1 && var.newbits <= 12 && floor(var.newbits) == var.newbits
    error_message = "newbits must be a whole number from 1 to 12."
  }

  validation {
    condition     = length(var.tiers) * length(var.zones) <= pow(2, var.newbits)
    error_message = "Too many subnets: tiers x zones must fit in 2^newbits blocks. Raise newbits."
  }

  validation {
    # AWS and most clouds reject subnets smaller than /28.
    condition     = try(tonumber(split("/", var.vpc_cidr)[1]) + var.newbits <= 28, true)
    error_message = "The subnets would be smaller than /28. Lower newbits or use a bigger vpc_cidr."
  }
}
