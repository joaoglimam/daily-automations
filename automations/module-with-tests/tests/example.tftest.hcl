# Runs the example in examples/basic, the way a consumer of the module would call it.
run "basic_example_plans" {
  command = plan

  module {
    source = "./examples/basic"
  }

  assert {
    condition     = output.private_subnets == ["10.0.48.0/20", "10.0.64.0/20", "10.0.80.0/20"]
    error_message = "Unexpected private subnets: ${jsonencode(output.private_subnets)}"
  }
}
