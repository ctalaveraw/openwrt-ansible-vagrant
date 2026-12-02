terraform {
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "0.9.9"
    }
  }
}

provider "libvirt" {
  uri = "qemu:///system"
}

data "libvirt_node_info" "outer" {}

output "outer_host" {
  description = "Hardware reported by the hypervisor that will run the Noble VM."
  value = {
    cpu_model    = data.libvirt_node_info.outer.cpu_model
    logical_cpus = data.libvirt_node_info.outer.cpu_cores_total
  }
}
