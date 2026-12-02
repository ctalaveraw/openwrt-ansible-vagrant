locals {
  lab_host_name = "openwrt-lab-host"
  lab_ssh_key   = trimspace(file(pathexpand("~/.ssh/openwrt-lab/id_ed25519.pub")))
}

resource "libvirt_cloudinit_disk" "lab_host" {
  name = "${local.lab_host_name}-seed"

  meta_data = yamlencode({
    instance-id    = local.lab_host_name
    local-hostname = local.lab_host_name
  })

  user_data = join("\n", [
    "#cloud-config",
    yamlencode({
      ssh_authorized_keys = [local.lab_ssh_key]
      ssh_pwauth          = false
    })
  ])
}

resource "libvirt_volume" "lab_host_seed" {
  name = "${local.lab_host_name}-seed.iso"
  pool = "default"

  target = {
    format = { type = "iso" }
  }

  create = {
    content = { url = libvirt_cloudinit_disk.lab_host.path }
  }
}

resource "libvirt_domain" "lab_host" {
  name    = local.lab_host_name
  type    = "kvm"
  running = true

  vcpu        = 4
  memory      = 4194304
  memory_unit = "KiB"

  cpu = { mode = "host-passthrough" }

  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    boot_devices = [{ dev = "hd" }]
  }

  features = {
    acpi = true
    apic = {}
  }

  devices = {
    disks = [
      {
        device = "disk"
        driver = { name = "qemu", type = "qcow2" }
        source = { file = { file = libvirt_volume.lab_host_root.path } }
        target = { dev = "vda", bus = "virtio" }
      },
      {
        device    = "disk"
        read_only = true
        driver    = { name = "qemu", type = "raw" }
        source    = { file = { file = libvirt_volume.lab_host_seed.path } }
        target    = { dev = "vdb", bus = "virtio" }
      }
    ]

    interfaces = [
      {
        model  = { type = "virtio" }
        source = { network = { network = "default" } }
      }
    ]
  }
}
