# No network in tests: the http data source answers with fake ranges
# (192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24 and 2001:db8::/32 are for documentation).
override_data {
  target = data.http.meta
  values = {
    status_code = 200
    response_body = jsonencode({
      verifiable_password_authentication = false
      hooks                              = ["192.0.2.0/28", "2001:db8:1::/48"]
      actions                            = ["198.51.100.0/24", "192.0.2.0/28", "2001:db8:2::/48"]
      web                                = ["203.0.113.0/24"]
    })
  }
}

variables {
  # Not the default path, so a test run never touches a real allowlist.
  output_path = "test-allowlist.txt"
}

run "writes_the_ipv4_ranges_of_the_hooks_by_default" {
  command = plan

  assert {
    condition     = local_file.allowlist.content == "# GitHub hooks IPv4 ranges from https://api.github.com/meta. Managed by Terraform.\n192.0.2.0/28\n"
    error_message = "Unexpected allowlist:\n${local_file.allowlist.content}"
  }
}

run "merges_services_without_duplicates_and_sorts_them" {
  command = plan

  variables {
    services   = ["actions", "hooks"]
    ip_version = "both"
  }

  assert {
    condition     = output.ranges == ["192.0.2.0/28", "198.51.100.0/24", "2001:db8:1::/48", "2001:db8:2::/48"]
    error_message = "Unexpected ranges: ${jsonencode(output.ranges)}"
  }

  assert {
    condition     = output.range_count == 4
    error_message = "Expected 4 ranges."
  }
}

run "keeps_only_ipv6_when_asked" {
  command = plan

  variables {
    ip_version = "ipv6"
  }

  assert {
    condition     = output.ranges == ["2001:db8:1::/48"]
    error_message = "Unexpected ranges: ${jsonencode(output.ranges)}"
  }
}

run "renders_nginx_allow_rules_that_end_with_deny_all" {
  command = plan

  variables {
    services = ["web"]
    format   = "nginx"
  }

  assert {
    condition     = local_file.allowlist.content == "# GitHub web IPv4 ranges from https://api.github.com/meta. Managed by Terraform.\nallow 203.0.113.0/24;\ndeny all;\n"
    error_message = "Unexpected nginx rules:\n${local_file.allowlist.content}"
  }
}

# The test command deletes the file when it finishes.
run "writes_the_file" {
  command = apply

  assert {
    condition     = fileexists(output.allowlist_path)
    error_message = "The allowlist file was not created."
  }
}

run "fails_when_the_api_does_not_answer_200" {
  command = plan

  override_data {
    target = data.http.meta
    values = {
      status_code   = 503
      response_body = "{}"
    }
  }

  expect_failures = [data.http.meta]
}

run "fails_when_the_answer_has_no_ranges_for_the_service" {
  command = plan

  variables {
    services = ["pages"]
  }

  expect_failures = [local_file.allowlist]
}

run "rejects_an_unknown_service" {
  command = plan

  variables {
    services = ["ssh"]
  }

  expect_failures = [var.services]
}

run "rejects_an_unknown_format_and_ip_version" {
  command = plan

  variables {
    format     = "csv"
    ip_version = "ipv5"
  }

  expect_failures = [var.format, var.ip_version]
}
