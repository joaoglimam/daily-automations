---
name: Docker Nginx
date: 2026-12-24
language: Terraform
summary: Runs an nginx container with a port mapping using the docker provider.
---

# Docker Nginx

Terraform automation, 2026-12-24.

## Problem

A container started with a long `docker run` command is hard to repeat exactly: the port, the
restart policy, the image tag and the files inside live only in someone's shell history. This
configuration describes the same container as code, so `apply` creates it, a change updates it,
and `destroy` removes it.

## How to run

Terraform 1.7 or later and a running Docker daemon (Docker Desktop, or Docker on Linux).

```shell
terraform -chdir=automations/docker-nginx init
terraform -chdir=automations/docker-nginx apply
curl http://127.0.0.1:8080
terraform -chdir=automations/docker-nginx destroy
```

- `nginx_version` is a fixed tag (default `1.30-alpine`); `latest` is rejected, so every apply runs the same image.
- `external_port` (default 8080) must be 1024 or above. `bind_address` defaults to `127.0.0.1`,
  so the page is only reachable from this machine; use `0.0.0.0` to open it to the network.
- `page_title` is written into `index.html` inside the container, HTML-escaped.
- The container restarts unless it was stopped on purpose, and has a health check (`docker ps` shows `healthy`).
- `destroy` keeps the image on the machine (`keep_locally`), so the next `apply` is fast.
- Set `DOCKER_HOST` to manage a daemon on another machine.

Run the tests (no Docker needed: the provider is mocked):

```shell
terraform -chdir=automations/docker-nginx test
```

## Example output

```text
$ terraform apply -var page_title="Release 1.4.2"
...
Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

container_name = "web-demo"
image = "nginx:1.30-alpine"
url = "http://127.0.0.1:8080"

$ curl -s http://127.0.0.1:8080 | grep h1
  <h1>Release 1.4.2</h1>
```

## What it shows

- A third-party provider (`kreuzwerker/docker`), pinned, with an empty provider block configured by environment.
- Two resources linked by a reference: the container uses `docker_image.nginx.image_id`.
- Nested blocks (`ports`, `upload`, `healthcheck`) and `templatefile` for the page.
- Validation for safe defaults: no `latest` tag, no privileged port, localhost unless asked otherwise.
- `mock_provider` in `terraform test`, so plan and apply are tested without a Docker daemon.
