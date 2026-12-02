# Rebuild and tear down the nested OpenWrt lab

Run commands from the repository root on the Ubuntu controller. This runbook assumes
the controller has passed `make host-check` and supports nested KVM.

| Layer | Owner | What it manages |
| --- | --- | --- |
| Laptop | `terraform/outer` | The Noble VM `openwrt-lab-host`, its root disk, Noble base volume and cloud-init media |
| Inside Noble | `make nested-baseline` | KVM, system libvirt and access for the `ubuntu` operator |
| Inside Noble | `terraform/inner` | The `openwrt-lab` pool, OpenWrt base disk, r1 writable overlay, management network and router VM |

Keep the worktree containing both Terraform states, the controller SSH identity and
the image cache across rebuilds. Guest configuration written only to r1’s overlay
is lost when the inner stack is destroyed. The direct `openwrt-first-boot` VM
belongs to the separate [first-boot lab](first-boot.md).

## Bring up Noble

```sh
make fetch-noble && make prepare-image
```

Copy the absolute prepared `.img` path printed by `make prepare-image`. Enter it
at the following prompt in the same shell used for Terraform.

```sh
printf 'Prepared OpenWrt image path: '
IFS= read -r TF_VAR_prepared_image_path
export TF_VAR_prepared_image_path
test -r "$TF_VAR_prepared_image_path"
```

```sh
terraform -chdir=terraform/outer init &&
  terraform -chdir=terraform/outer plan -out=.terraform/outer-up.tfplan
```

From empty state, expect five additions. After reviewing the plan, apply it and
look up the new IPv4 lease. DHCP can take a few seconds after the VM starts.

```sh
terraform -chdir=terraform/outer apply .terraform/outer-up.tfplan
virsh -c qemu:///system domifaddr openwrt-lab-host --source lease
```

Once the IPv4 row appears, export the address for Ansible.

```sh
LAB_HOST_IP=$(LC_ALL=C virsh -c qemu:///system domifaddr openwrt-lab-host --source lease |
  awk '$3 == "ipv4" {sub(/\/.*/, "", $4); print $4; exit}')
export LAB_HOST_IP
printf 'Noble IPv4: %s\n' "${LAB_HOST_IP:?wait for the IPv4 lease and retry}"
```

## Verify Noble’s identity and configure libvirt

A rebuild creates a new guest SSH host key. Read its fingerprint from the
named VM’s disk through the laptop’s libvirt connection. Use read-only mode.
If cloud-init is still generating keys, wait and repeat.

```sh
sudo guestfish --ro -c qemu:///system -d openwrt-lab-host -i \
  cat /etc/ssh/ssh_host_ed25519_key.pub | ssh-keygen -E sha256 -lf -
```

After obtaining the fingerprint, refresh just the Noble alias in the lab’s
known-hosts file. At the SSH prompt, enter the fingerprint from the disk.
Proceed when SSH succeeds and cloud-init reports `status: done`.

```sh
lab="$HOME/.ssh/openwrt-lab"
touch "$lab/known_hosts"
ssh-keygen -R openwrt-lab-host -f "$lab/known_hosts"
ssh -i "$lab/id_ed25519" -o IdentitiesOnly=yes \
  -o HostKeyAlias=openwrt-lab-host -o HostKeyAlgorithms=ssh-ed25519 \
  -o UserKnownHostsFile="$lab/known_hosts" -o StrictHostKeyChecking=ask \
  "ubuntu@$LAB_HOST_IP" 'hostname && cloud-init status --wait'
```

```sh
make nested-baseline && make nested-baseline
```

On a fresh Noble guest the first run installs packages. The second should
report `changed=0`, `unreachable=0` and `failed=0`.

## Bring up r1 and verify SSH

```sh
terraform -chdir=terraform/inner init &&
  terraform -chdir=terraform/inner plan -out=.terraform/inner-up.tfplan
```

From empty state, expect five additions. After reviewing the plan:

```sh
terraform -chdir=terraform/inner apply .terraform/inner-up.tfplan
scripts/lab-host-ssh -t ubuntu@openwrt-lab-host \
  'virsh -c qemu:///system console openwrt-r1'
```

Press Enter for the OpenWrt prompt. Run this **inside r1**, note the ED25519
fingerprint, then press **Ctrl+]** to return to the laptop.

```sh
dropbearkey -y -f /etc/dropbear/dropbear_ed25519_host_key
```

Back on the laptop, refresh the r1 alias after a rebuild. At the SSH prompt,
enter the fingerprint from the serial console. The proxy connects through Noble
so `192.168.1.1` resolves on the inner lab network. If the first connection is
refused during boot, wait a few seconds and repeat the SSH command.

```sh
ssh-keygen -R openwrt-r1 -f "$lab/known_hosts"
ssh -i "$lab/id_ed25519" -o IdentitiesOnly=yes \
  -o HostKeyAlias=openwrt-r1 -o HostKeyAlgorithms=ssh-ed25519 \
  -o UserKnownHostsFile="$lab/known_hosts" -o StrictHostKeyChecking=ask \
  -o 'ProxyCommand=./scripts/lab-host-ssh -W %h:%p ubuntu@openwrt-lab-host' \
  root@192.168.1.1 'cat /etc/openwrt_release'
```

The tested image reports OpenWrt `25.12.6`, revision `r33311-981c978eff`,
target `x86/64`. Finish with a fresh plan for each stack. Both should exit `0`.

```sh
terraform -chdir=terraform/outer plan -input=false -detailed-exitcode &&
  terraform -chdir=terraform/inner plan -input=false -detailed-exitcode
```

## Tear down from the inside out

The inner provider reaches libvirt over SSH through Noble, so Noble must stay up
until inner teardown and verification finish. Review the five inner resources
before answering Terraform’s confirmation prompt.

```sh
terraform -chdir=terraform/inner destroy
```

```sh
terraform -chdir=terraform/inner state list &&
  scripts/lab-host-ssh ubuntu@openwrt-lab-host '
    virsh -c qemu:///system list --all &&
    virsh -c qemu:///system net-list --all &&
    virsh -c qemu:///system pool-list --all
  '
```

Expect empty inner state. Verify that `openwrt-r1`, `openwrt-r1-mgmt` and the
`openwrt-lab` pool are gone. Stop here to retain the configured Noble hypervisor
for another router experiment.

For full teardown, review the outer plan. The current stack owns five objects:
the Noble domain, its root overlay, its base volume, the seed volume and the
generated cloud-init disk.

```sh
terraform -chdir=terraform/outer plan -destroy -out=.terraform/outer-down.tfplan
```

After confirming the resource names, apply that saved plan once.

```sh
terraform -chdir=terraform/outer apply .terraform/outer-down.tfplan &&
  terraform -chdir=terraform/outer state list &&
  virsh -c qemu:///system list --all &&
  virsh -c qemu:///system vol-list --pool default &&
  virsh -c qemu:///system net-info default
```

Expect empty outer state, the Noble domain and its lab volumes gone, and the
laptop’s shared `default` network still active. If a plan becomes stale, make
and review a fresh plan in the same Terraform directory.