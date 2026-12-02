resource "libvirt_pool" "lab" {
  name = "openwrt-lab"
  type = "dir"

  target = {
    path = "/var/lib/libvirt/images/openwrt-lab"
  }
}
