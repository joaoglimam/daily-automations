output "file_paths" {
  description = "Path of the generated file for each service."
  value       = { for name, file in local_file.env : name => file.filename }
}

output "service_count" {
  description = "Number of services read from the YAML file."
  value       = length(local.env_files)
}
