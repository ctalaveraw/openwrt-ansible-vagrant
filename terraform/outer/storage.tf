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

resource "libvirt_volume" "lab_host_root" {
  name       = "openwrt-lab-host-root.qcow2"
  pool       = "default"
  capacity   = 32 * 1024 * 1024 * 1024
  allocation = 0

  target = {
    format = { type = "qcow2" }
  }

  backing_store = {
    path   = libvirt_volume.noble_base.path
    format = { type = "qcow2" }
  }
}
