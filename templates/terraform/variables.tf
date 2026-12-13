variable "name" {
  description = "Name used in the greeting."
  type        = string
  default     = "__SLUG__"

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "The name must not be empty."
  }
}
