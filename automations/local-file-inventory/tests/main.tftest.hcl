variables {
  # Not the default path, so a test run never touches a real inventory.
  output_path = "test-inventory.ini"
  hosts = {
    web-02 = { address = "192.0.2.12", group = "web" }
    db-01  = { address = "192.0.2.21", group = "db" }
    web-01 = { address = "192.0.2.11", group = "web" }
  }
}

run "renders_hosts_by_group" {
  command = plan

  assert {
    condition     = local_file.inventory.content == <<-EOT
      # Managed by Terraform. Manual changes will be overwritten.

      [db]
      db-01 ansible_host=192.0.2.21

      [web]
      web-01 ansible_host=192.0.2.11
      web-02 ansible_host=192.0.2.12
    EOT
    error_message = "Unexpected inventory:\n${local_file.inventory.content}"
  }

  assert {
    condition     = output.host_count == { db = 1, web = 2 }
    error_message = "Unexpected host count: ${jsonencode(output.host_count)}"
  }
}

# The test command deletes the file when it finishes.
run "writes_the_file" {
  command = apply

  assert {
    condition     = fileexists(output.inventory_path)
    error_message = "The inventory file was not created."
  }
}

run "rejects_no_hosts" {
  command = plan

  variables {
    hosts = {}
  }

  expect_failures = [var.hosts]
}

run "rejects_invalid_host_name" {
  command = plan

  variables {
    hosts = { "web 01" = { address = "192.0.2.11", group = "web" } }
  }

  expect_failures = [var.hosts]
}

run "rejects_invalid_address" {
  command = plan

  variables {
    hosts = { web-01 = { address = "192.0.2.256", group = "web" } }
  }

  expect_failures = [var.hosts]
}

run "rejects_duplicate_address" {
  command = plan

  variables {
    hosts = {
      web-01 = { address = "192.0.2.11", group = "web" }
      web-02 = { address = "192.0.2.11", group = "web" }
    }
  }

  expect_failures = [var.hosts]
}

run "rejects_reserved_group" {
  command = plan

  variables {
    hosts = { web-01 = { address = "192.0.2.11", group = "all" } }
  }

  expect_failures = [var.hosts]
}

run "rejects_empty_output_path" {
  command = plan

  variables {
    output_path = " "
  }

  expect_failures = [var.output_path]
}
