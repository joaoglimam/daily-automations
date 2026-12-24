output "url" {
  description = "Where to open the page."
  value       = "http://${var.bind_address == "0.0.0.0" ? "localhost" : var.bind_address}:${var.external_port}"
}

output "container_name" {
  description = "Name of the running container, for docker logs or docker exec."
  value       = docker_container.web.name
}

output "image" {
  description = "The image the container runs."
  value       = docker_image.nginx.name
}
