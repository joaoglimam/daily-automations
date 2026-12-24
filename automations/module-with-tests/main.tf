terraform {
  # Validation that reads another variable (newbits checks tiers and zones) needs 1.9.
  required_version = ">= 1.9"
}

locals {
  # One entry per tier and zone, numbered tier by tier: public-a = 0, public-b = 1, private-a = 2 ...
  subnet_list = flatten([
    for tier_index, tier in var.tiers : [
      for zone_index, zone in var.zones : {
        key   = "${tier}-${zone}"
        tier  = tier
        zone  = zone
        index = tier_index * length(var.zones) + zone_index
      }
    ]
  ])

  # cidrsubnet(prefix, newbits, n) returns the n-th block of size prefix + newbits.
  subnets = {
    for subnet in local.subnet_list : subnet.key => {
      cidr = cidrsubnet(var.vpc_cidr, var.newbits, subnet.index)
      tier = subnet.tier
      zone = subnet.zone
    }
  }
}
