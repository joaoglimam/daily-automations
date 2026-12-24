# No Docker daemon needed: the provider is mocked, so plan and apply only run Terraform's logic.
mock_provider "docker" {
  mock_resource "docker_image" {
    defaults = {
      image_id = "sha256:0000000000000000000000000000000000000000000000000000000000000001"
    }
  }
}

run "maps_the_port_on_localhost_by_default" {
  command = plan

  assert {
    condition     = docker_image.nginx.name == "nginx:1.30-alpine"
    error_message = "Unexpected image: ${docker_image.nginx.name}"
  }

  assert {
    condition = one(docker_container.web.ports) == {
      internal = 80
      external = 8080
      ip       = "127.0.0.1"
      protocol = "tcp"
    }
    error_message = "Unexpected port mapping: ${jsonencode(docker_container.web.ports)}"
  }

  assert {
    condition     = docker_container.web.restart == "unless-stopped" && docker_container.web.name == "web-demo"
    error_message = "Unexpected name or restart policy."
  }
}

run "uploads_a_page_with_the_title" {
  command = plan

  variables {
    page_title = "Release 1.4.2"
  }

  assert {
    condition     = strcontains(one(docker_container.web.upload).content, "<h1>Release 1.4.2</h1>")
    error_message = "The page does not show the title."
  }

  assert {
    condition     = one(docker_container.web.upload).file == "/usr/share/nginx/html/index.html"
    error_message = "The page is not uploaded to the nginx web root."
  }
}

run "uses_the_image_id_and_reports_the_url" {
  command = apply

  variables {
    external_port = 9090
    bind_address  = "0.0.0.0"
  }

  assert {
    condition     = docker_container.web.image == "sha256:0000000000000000000000000000000000000000000000000000000000000001"
    error_message = "The container does not use the pulled image."
  }

  assert {
    condition     = output.url == "http://localhost:9090"
    error_message = "Unexpected URL: ${output.url}"
  }
}

run "rejects_a_privileged_port" {
  command = plan

  variables {
    external_port = 80
  }

  expect_failures = [var.external_port]
}

run "rejects_a_latest_tag" {
  command = plan

  variables {
    nginx_version = "latest"
  }

  expect_failures = [var.nginx_version]
}

run "rejects_a_bad_container_name_and_address" {
  command = plan

  variables {
    container_name = "web demo"
    bind_address   = "localhost"
  }

  expect_failures = [var.container_name, var.bind_address]
}

run "escapes_html_in_the_title" {
  command = plan

  variables {
    page_title = "<script>alert(1)</script>"
  }

  assert {
    condition     = strcontains(one(docker_container.web.upload).content, "&lt;script&gt;alert(1)&lt;/script&gt;")
    error_message = "The title was not escaped."
  }
}
