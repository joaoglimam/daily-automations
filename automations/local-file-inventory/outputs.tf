output "inventory_path" {
  description = "Path of the generated inventory file."
  value       = local_file.inventory.filename
}

output "host_count" {
  description = "Number of hosts in each group."
  value       = { for group, names in local.groups : group => length(names) }
}
