output "allowlist_path" {
  description = "Path of the generated allowlist."
  value       = local_file.allowlist.filename
}

output "ranges" {
  description = "The CIDR ranges written to the file, sorted."
  value       = local.ranges
}

output "range_count" {
  description = "Number of ranges in the file."
  value       = length(local.ranges)
}
