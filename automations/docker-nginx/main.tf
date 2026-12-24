terraform {
  required_version = ">= 1.7"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "4.7.0"
    }
  }
}

# Talks to the local Docker daemon. Set DOCKER_HOST to use another one,
# for example ssh://user@build-host.example.com.
provider "docker" {}

locals {
  # The title goes into HTML, so escape it: & first, then < and >.
  safe_title = replace(replace(replace(var.page_title, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
}

resource "docker_image" "nginx" {
  name = "nginx:${var.nginx_version}"
  # Keep the image on destroy: other containers may use it, and the next apply is faster.
  keep_locally = true
}

resource "docker_container" "web" {
  name    = var.container_name
  image   = docker_image.nginx.image_id
  restart = "unless-stopped"

  ports {
    internal = 80
    external = var.external_port
    ip       = var.bind_address
    protocol = "tcp"
  }

  # Written into the container when it is created; a new title replaces the container.
  upload {
    file    = "/usr/share/nginx/html/index.html"
    content = templatefile("${path.module}/index.html.tftpl", { title = local.safe_title, version = var.nginx_version })
  }

  healthcheck {
    test     = ["CMD", "wget", "-q", "--spider", "http://127.0.0.1/"]
    interval = "30s"
    timeout  = "3s"
    retries  = 3
  }
}
