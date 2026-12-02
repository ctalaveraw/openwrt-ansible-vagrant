terraform {
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "0.9.9"
    }
  }
}

locals {
  ssh_command = abspath("${path.module}/../../scripts/lab-host-ssh")
}

provider "libvirt" {
  uri = "qemu+sshcmd://ubuntu@openwrt-lab-host/system?command=${urlencode(local.ssh_command)}"
}

data "libvirt_node_info" "inner" {}

output "inner_logical_cpus" {
  value = data.libvirt_node_info.inner.cpu_cores_total
}
