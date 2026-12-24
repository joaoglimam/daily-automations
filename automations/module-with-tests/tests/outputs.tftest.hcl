# Plan only: the module has no resources, so every output is known at plan time.
variables {
  vpc_cidr = "10.20.0.0/16"
  zones    = ["eu-west-1a", "eu-west-1b"]
}

run "splits_the_vpc_by_tier_then_zone" {
  command = plan

  assert {
    condition = output.subnets == {
      "public-eu-west-1a"  = { cidr = "10.20.0.0/20", tier = "public", zone = "eu-west-1a" }
      "public-eu-west-1b"  = { cidr = "10.20.16.0/20", tier = "public", zone = "eu-west-1b" }
      "private-eu-west-1a" = { cidr = "10.20.32.0/20", tier = "private", zone = "eu-west-1a" }
      "private-eu-west-1b" = { cidr = "10.20.48.0/20", tier = "private", zone = "eu-west-1b" }
    }
    error_message = "Unexpected subnets: ${jsonencode(output.subnets)}"
  }

  assert {
    condition     = output.cidrs_by_tier == { public = ["10.20.0.0/20", "10.20.16.0/20"], private = ["10.20.32.0/20", "10.20.48.0/20"] }
    error_message = "Unexpected CIDRs by tier: ${jsonencode(output.cidrs_by_tier)}"
  }

  assert {
    condition     = output.subnet_count == 4 && output.free_subnets == 12
    error_message = "Expected 4 subnets used and 12 free."
  }
}

run "keeps_existing_cidrs_when_a_tier_is_added_at_the_end" {
  command = plan

  variables {
    tiers = ["public", "private", "data"]
  }

  assert {
    condition     = output.subnets["private-eu-west-1b"].cidr == "10.20.48.0/20"
    error_message = "Adding a tier at the end moved an existing subnet."
  }

  assert {
    condition     = output.cidrs_by_tier["data"] == ["10.20.64.0/20", "10.20.80.0/20"]
    error_message = "Unexpected data CIDRs: ${jsonencode(output.cidrs_by_tier["data"])}"
  }
}

run "uses_smaller_subnets_with_more_newbits" {
  command = plan

  variables {
    newbits = 8
  }

  assert {
    condition     = output.subnets["public-eu-west-1b"].cidr == "10.20.1.0/24"
    error_message = "Expected /24 subnets with newbits = 8."
  }

  assert {
    condition     = length(distinct(values(output.subnets)[*].cidr)) == output.subnet_count
    error_message = "Two subnets have the same CIDR."
  }
}
