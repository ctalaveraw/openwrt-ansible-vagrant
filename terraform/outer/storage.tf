locals {
  noble_image = "ubuntu-noble-amd64-20261017.qcow2"
}

resource "libvirt_volume" "noble_base" {
  name = "openwrt-lab-${local.noble_image}"
  pool = "default"

  target = {
    format = { type = "qcow2" }
  }

  create = {
    content = {
      url = pathexpand("~/.cache/openwrt-lab/images/${local.noble_image}")
    }
  }
}
