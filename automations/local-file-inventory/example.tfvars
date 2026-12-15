# Fake hosts. 192.0.2.0/24 is reserved for documentation.
hosts = {
  web-01 = { address = "192.0.2.11", group = "web" }
  web-02 = { address = "192.0.2.12", group = "web" }
  db-01  = { address = "192.0.2.21", group = "db" }
}
