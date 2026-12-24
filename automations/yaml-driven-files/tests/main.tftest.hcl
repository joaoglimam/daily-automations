variables {
  config_path = "tests/fixtures/valid.yaml"
  # Not the default folder, so a test run never touches real generated files.
  output_dir = "test-output"
}

run "renders_one_env_file_per_service" {
  command = plan

  assert {
    condition     = keys(local_file.env) == ["api", "worker"]
    error_message = "Unexpected files: ${jsonencode(keys(local_file.env))}"
  }

  assert {
    condition     = local_file.env["api"].content == "# Managed by Terraform from tests/fixtures/valid.yaml.\nDEBUG=false\nLOG_LEVEL=info\nPORT=8080\n"
    error_message = "Unexpected api.env:\n${local_file.env["api"].content}"
  }

  assert {
    condition     = local_file.env["worker"].filename == "test-output/worker.env"
    error_message = "Unexpected path: ${local_file.env["worker"].filename}"
  }

  assert {
    condition     = output.service_count == 2
    error_message = "Unexpected service count: ${output.service_count}"
  }
}

# The test command deletes the files when it finishes.
run "writes_the_files" {
  command = apply

  assert {
    condition     = alltrue([for path in values(output.file_paths) : fileexists(path)])
    error_message = "Some files were not created: ${jsonencode(output.file_paths)}"
  }
}

run "rejects_a_missing_file" {
  command = plan

  variables {
    config_path = "tests/fixtures/missing.yaml"
  }

  expect_failures = [var.config_path]
}

run "rejects_invalid_yaml" {
  command = plan

  variables {
    config_path = "tests/fixtures/not-yaml.yaml"
  }

  expect_failures = [var.config_path]
}

run "rejects_no_services" {
  command = plan

  variables {
    config_path = "tests/fixtures/empty.yaml"
  }

  expect_failures = [var.config_path]
}

run "rejects_invalid_service_name" {
  command = plan

  variables {
    config_path = "tests/fixtures/bad-service-name.yaml"
  }

  expect_failures = [var.config_path]
}

run "rejects_invalid_setting_name" {
  command = plan

  variables {
    config_path = "tests/fixtures/bad-key.yaml"
  }

  expect_failures = [var.config_path]
}

run "rejects_nested_values" {
  command = plan

  variables {
    config_path = "tests/fixtures/nested-value.yaml"
  }

  expect_failures = [var.config_path]
}

run "rejects_empty_output_dir" {
  command = plan

  variables {
    output_dir = " "
  }

  expect_failures = [var.output_dir]
}
