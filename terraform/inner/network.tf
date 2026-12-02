resource "libvirt_network" "r1_mgmt" {
  name      = "openwrt-r1-mgmt"
  autostart = true

  bridge = {
    name = "virbr-owrt"
  }

  dns = {
    enable = "no"
  }

  ips = [{
    address = "192.168.1.2"
    prefix  = 30
  }]
}
