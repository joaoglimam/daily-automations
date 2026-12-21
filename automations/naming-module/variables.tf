variable "prefix" {
  description = "Short company or project code that starts every name, for example acme."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,9}$", var.prefix))
    error_message = "The prefix must be 2 to 10 lowercase letters or digits and start with a letter."
  }
}

variable "environment" {
  description = "Environment the resources belong to: dev, test or prod."
  type        = string

  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "The environment must be dev, test or prod."
  }
}

variable "components" {
  description = "Parts of the system that need a name, for example [\"web\", \"db\"]. Each one gets its own name."
  type        = list(string)

  validation {
    condition     = length(var.components) > 0
    error_message = "Give at least one component."
  }

  validation {
    condition     = alltrue([for c in var.components : can(regex("^[a-z][a-z0-9]{0,11}$", c))])
    error_message = "Components must be 1 to 12 lowercase letters or digits and start with a letter."
  }

  validation {
    condition     = length(distinct(var.components)) == length(var.components)
    error_message = "Components must be unique."
  }
}

variable "suffix_length" {
  description = "Length of the random suffix added to every name: 0 for none, or 4 to 8."
  type        = number
  default     = 4

  validation {
    condition     = var.suffix_length == 0 || (var.suffix_length >= 4 && var.suffix_length <= 8 && floor(var.suffix_length) == var.suffix_length)
    error_message = "The suffix length must be 0 or a whole number from 4 to 8."
  }
}
