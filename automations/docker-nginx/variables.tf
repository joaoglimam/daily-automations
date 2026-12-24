variable "container_name" {
  description = "Name of the container."
  type        = string
  default     = "web-demo"

  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9_.-]*$", var.container_name))
    error_message = "Container names start with a letter or digit and use only letters, digits, _, . and -."
  }
}

variable "nginx_version" {
  description = "nginx image tag. A fixed version, so every apply runs the same image."
  type        = string
  default     = "1.30-alpine"

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+(\\.[0-9]+)?(-alpine)?$", var.nginx_version))
    error_message = "Use a version tag such as 1.30-alpine or 1.30.1, not latest."
  }
}

variable "external_port" {
  description = "Port on the host that forwards to port 80 in the container."
  type        = number
  default     = 8080

  validation {
    condition     = var.external_port >= 1024 && var.external_port <= 65535 && floor(var.external_port) == var.external_port
    error_message = "Use a port from 1024 to 65535 (lower ports need root on Linux)."
  }
}

variable "bind_address" {
  description = "Host address to listen on. 127.0.0.1 keeps the page on this machine; 0.0.0.0 opens it to the network."
  type        = string
  default     = "127.0.0.1"

  validation {
    condition     = can(cidrnetmask("${var.bind_address}/32"))
    error_message = "bind_address must be an IPv4 address such as 127.0.0.1 or 0.0.0.0."
  }
}

variable "page_title" {
  description = "Title shown on the page."
  type        = string
  default     = "Hello from Terraform"
}
