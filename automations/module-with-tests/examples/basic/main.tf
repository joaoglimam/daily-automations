terraform {
  required_version = ">= 1.9"
}

# Fake values: three zones, the default public and private tiers, /20 subnets.
module "network" {
  source = "../.."

  vpc_cidr = "10.0.0.0/16"
  zones    = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

output "public_subnets" {
  description = "CIDRs for the public subnets, one per zone."
  value       = module.network.cidrs_by_tier["public"]
}

output "private_subnets" {
  description = "CIDRs for the private subnets, one per zone."
  value       = module.network.cidrs_by_tier["private"]
}
