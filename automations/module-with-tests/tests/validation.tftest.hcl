variables {
  vpc_cidr = "10.20.0.0/16"
  zones    = ["eu-west-1a", "eu-west-1b"]
}

run "rejects_an_invalid_cidr" {
  command = plan

  variables {
    vpc_cidr = "10.20.0.0/33"
  }

  expect_failures = [var.vpc_cidr]
}

run "rejects_a_cidr_with_host_bits_set" {
  command = plan

  variables {
    vpc_cidr = "10.20.5.0/16"
  }

  expect_failures = [var.vpc_cidr]
}

run "rejects_duplicate_zones" {
  command = plan

  variables {
    zones = ["eu-west-1a", "eu-west-1a"]
  }

  expect_failures = [var.zones]
}

run "rejects_no_tiers" {
  command = plan

  variables {
    tiers = []
  }

  expect_failures = [var.tiers]
}

run "rejects_more_subnets_than_fit" {
  command = plan

  variables {
    tiers   = ["public", "private", "data"]
    newbits = 2
  }

  expect_failures = [var.newbits]
}

run "rejects_subnets_smaller_than_a_slash_28" {
  command = plan

  variables {
    vpc_cidr = "10.20.0.0/24"
    newbits  = 6
  }

  expect_failures = [var.newbits]
}
