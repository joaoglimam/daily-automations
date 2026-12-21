variables {
  prefix      = "acme"
  environment = "dev"
  components  = ["web", "db"]
}

# The random suffix is only known after apply. The random provider creates
# nothing outside the state, so applying in a test is safe.
run "builds_names_with_a_random_suffix" {
  command = apply

  assert {
    condition     = can(regex("^acme-dev-web-[a-z0-9]{4}$", output.names["web"]))
    error_message = "Unexpected name: ${output.names["web"]}"
  }

  assert {
    condition     = can(regex("^acme-dev-db-[a-z0-9]{4}$", output.names["db"]))
    error_message = "Unexpected name: ${output.names["db"]}"
  }

  assert {
    condition     = output.suffix == substr(output.names["web"], length(output.names["web"]) - 4, 4)
    error_message = "Every name must end with the shared suffix."
  }

  assert {
    condition     = output.compact_names["web"] == replace(output.names["web"], "-", "")
    error_message = "Unexpected compact name: ${output.compact_names["web"]}"
  }
}

run "builds_names_without_a_suffix" {
  command = plan

  variables {
    suffix_length = 0
  }

  assert {
    condition     = output.names == { web = "acme-dev-web", db = "acme-dev-db" }
    error_message = "Unexpected names: ${jsonencode(output.names)}"
  }

  assert {
    condition     = output.compact_names == { web = "acmedevweb", db = "acmedevdb" }
    error_message = "Unexpected compact names: ${jsonencode(output.compact_names)}"
  }

  assert {
    condition     = output.suffix == ""
    error_message = "The suffix must be empty when suffix_length is 0."
  }
}

# Storage-account style names: 24 characters at most, the suffix is kept.
run "shortens_long_compact_names" {
  command = apply

  variables {
    prefix        = "contoso"
    environment   = "prod"
    components    = ["telemetry123"]
    suffix_length = 6
  }

  assert {
    condition     = length(output.compact_names["telemetry123"]) == 24
    error_message = "Compact name is ${length(output.compact_names["telemetry123"])} characters, expected 24."
  }

  assert {
    condition     = can(regex("^contosoprodtelemet[a-z0-9]{6}$", output.compact_names["telemetry123"]))
    error_message = "Unexpected compact name: ${output.compact_names["telemetry123"]}"
  }
}

run "rejects_invalid_prefix" {
  command = plan

  variables {
    prefix = "1Acme"
  }

  expect_failures = [var.prefix]
}

run "rejects_unknown_environment" {
  command = plan

  variables {
    environment = "qa"
  }

  expect_failures = [var.environment]
}

run "rejects_no_components" {
  command = plan

  variables {
    components = []
  }

  expect_failures = [var.components]
}

run "rejects_invalid_component" {
  command = plan

  variables {
    components = ["web_01"]
  }

  expect_failures = [var.components]
}

run "rejects_duplicate_components" {
  command = plan

  variables {
    components = ["web", "web"]
  }

  expect_failures = [var.components]
}

run "rejects_invalid_suffix_length" {
  command = plan

  variables {
    suffix_length = 3
  }

  expect_failures = [var.suffix_length]
}
