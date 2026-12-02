variable "prepared_image_path" {
  type        = string
  description = "Absolute path on the controller printed by make prepare-image."
}

resource "libvirt_volume" "openwrt_base" {
  name = "openwrt-base.raw"
  pool = libvirt_pool.lab.name

  target = {
    format = { type = "raw" }
  }

  create = {
    content = { url = var.prepared_image_path }
  }
}
