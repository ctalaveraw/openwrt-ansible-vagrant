# OpenWrt lab on libvirt

Boot an OpenWrt x86-64 router on an isolated network and manage it from a local Ansible controller. The reference host is Ubuntu 24.04 on x86-64 with KVM. The first-boot test reached OpenWrt 25.12.6 over SSH using a key installed in the disk image before boot.

## Prepare the controller and image

Run from the checkout as the account that will operate the lab. The bootstrap needs Make and Python 3.12–3.14 with venv and pip support. On a stock Noble host, install missing prerequisites with `sudo apt install make python3-venv openssh-client`.
Ansible uses ansible/inventories/controller.yml to run tasks locally on the laptop. make nested-baseline uses ansible/inventories/nested.yml to connect to the disposable Ubuntu hypervisor over SSH. Set LAB_HOST_IP to the hypervisor’s current DHCP address before running that target.


```sh
make check
make baseline
make host-check
make prepare-image
```

| Command | Result |
| --- | --- |
| `make check` | Creates or reuses the project venv and runs an Ansible ping on localhost. |
| `make baseline` | Installs host tools, including guestfish, configures libvirt access, and ensures Vagrant and its libvirt plugin are available. If group membership changed, start a new login session. |
| `make host-check` | Checks Vagrant plugin discovery, operator access to system libvirt and KVM capabilities. |
| `make prepare-image` | Ensures the controller key exists, verifies the OpenWrt archive, and prints the path to a prepared raw disk. A second run verifies the embedded public key and reuses the template. |

The first boot uses `virsh` directly. It needs the prepared template, a separate writable volume, a libvirt network and a domain definition. Reachability is verified by logging in over SSH and reading the guest release.

- [Boot, verify, extend and tear down the lab](docs/first-boot.md)
- [Ownership and topology for multi-router labs](docs/lab-design.md)
- [Build, verify and tear down the nested OpenWrt lab](docs/nested-lab-lifecycle.md)