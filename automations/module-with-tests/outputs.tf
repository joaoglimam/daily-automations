output "subnets" {
  description = "Every subnet, keyed by \"<tier>-<zone>\", with its CIDR, tier and zone."
  value       = local.subnets
}

output "cidrs_by_tier" {
  description = "The CIDRs of each tier, in the order of var.zones."
  value = {
    for tier in var.tiers : tier => [for zone in var.zones : local.subnets["${tier}-${zone}"].cidr]
  }
}

output "subnet_count" {
  description = "Number of subnets planned."
  value       = length(local.subnets)
}

output "free_subnets" {
  description = "Blocks of the same size still free in the VPC range, for later tiers."
  value       = pow(2, var.newbits) - length(local.subnets)
}
