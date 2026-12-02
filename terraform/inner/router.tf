resource "libvirt_domain" "r1" {
  name    = "openwrt-r1"
  type    = "kvm"
  running = true

  vcpu        = 1
  memory      = 262144
  memory_unit = "KiB"

  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    boot_devices = [{ dev = "hd" }]
  }

  features = {
    acpi = true
  }

  devices = {
    disks = [{
      device = "disk"
      driver = { name = "qemu", type = "qcow2" }
      source = { file = { file = libvirt_volume.r1_root.path } }
      target = { dev = "vda", bus = "virtio" }
    }]

    interfaces = [{
      model  = { type = "virtio" }
      source = { network = { network = libvirt_network.r1_mgmt.name } }
    }]

    serials  = [{ target = { port = 0 } }]
    consoles = [{ target = { type = "serial", port = 0 } }]
  }
}
