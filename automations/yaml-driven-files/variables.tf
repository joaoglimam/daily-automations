variable "config_path" {
  description = "YAML file with a \"services\" map: one entry per service, each a map of settings."
  type        = string
  default     = "services.yaml"

  # Each check is wrapped in try(), so a bad file gives a clear message instead of a crash.
  validation {
    condition     = fileexists(var.config_path)
    error_message = "The config file does not exist."
  }

  validation {
    condition     = try(length(yamldecode(file(var.config_path)).services) > 0, false)
    error_message = "The file must be valid YAML with a non-empty \"services\" map."
  }

  validation {
    condition = try(alltrue([
      for name in keys(yamldecode(file(var.config_path)).services) :
      can(regex("^[a-z0-9]([a-z0-9-]*[a-z0-9])?$", name))
    ]), false)
    error_message = "Service names can only have lowercase letters, digits and hyphens, and cannot start or end with a hyphen."
  }

  validation {
    condition = try(alltrue(flatten([
      for settings in values(yamldecode(file(var.config_path)).services) : [
        for key, value in settings : can(regex("^[a-z][a-z0-9_]*$", key)) && can(tostring(value))
      ]
    ])), false)
    error_message = "Each setting needs a snake_case name and a plain value (text, number or true/false), not a list or a map."
  }
}

variable "output_dir" {
  description = "Folder for the generated files. A relative path starts at the folder where Terraform runs."
  type        = string
  default     = "generated"

  validation {
    condition     = length(trimspace(var.output_dir)) > 0
    error_message = "The output folder must not be empty."
  }
}
