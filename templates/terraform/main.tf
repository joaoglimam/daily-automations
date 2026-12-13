terraform {
  required_version = ">= 1.7"
}

locals {
  greeting = "Hello from ${var.name}"
}
