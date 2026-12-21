output "names" {
  description = "Name for each component: prefix-environment-component-suffix."
  value       = local.names
}

output "compact_names" {
  description = "Name for each component with no hyphens, 24 characters at most (for resources such as storage accounts)."
  value       = local.compact_names
}

output "suffix" {
  description = "The random suffix shared by every name, or an empty string when suffix_length is 0."
  value       = local.suffix
}
