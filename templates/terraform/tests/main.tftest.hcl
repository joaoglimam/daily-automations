run "default_greeting" {
  command = plan

  assert {
    condition     = output.greeting == "Hello from __SLUG__"
    error_message = "Unexpected greeting: ${output.greeting}"
  }
}

run "rejects_empty_name" {
  command = plan

  variables {
    name = " "
  }

  expect_failures = [var.name]
}
