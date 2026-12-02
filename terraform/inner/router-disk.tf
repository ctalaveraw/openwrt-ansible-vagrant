resource "libvirt_volume" "r1_root" {
  name       = "openwrt-r1-root.qcow2"
  pool       = libvirt_pool.lab.name
  capacity   = libvirt_volume.openwrt_base.capacity
  allocation = 0

  target = {
    format = { type = "qcow2" }
  }

  backing_store = {
    path   = libvirt_volume.openwrt_base.path
    format = { type = "raw" }
  }
}
