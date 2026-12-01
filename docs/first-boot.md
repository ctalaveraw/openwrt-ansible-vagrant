# First boot on a local libvirt host

Run from the repository root after `make prepare-image`. These are manual steps for a new instance. If a resource already exists, inspect it before retrying its creation. The two XML files under `libvirt/` describe the tested network and guest.

## Choose the network

```sh
labvirsh() { virsh -c qemu:///system "$@"; }
labvirsh net-list --all
labvirsh pool-list --all
ip -4 route get fibmatch 192.168.1.1
ip -4 route show table all root 192.168.1.0/30
```

The example uses guest LAN address `192.168.1.1`, bridge `virbr-owrt` at `192.168.1.2/30`, and the active `default` storage pool. Use it only where that small prefix is available. A physical LAN or VPN using that range requires a different management subnet and a matching guest LAN address. Keep the router on an isolated network during first boot.

```sh
labvirsh net-create libvirt/first-boot-network.xml
```

## Import one writable disk

Set `template` to the absolute filename printed after `Built` or `Reused` by `make prepare-image`. Substitute that path in the first line. The operator key and prepared images live outside the checkout.

```sh
template='/absolute/path/from-make-prepare-image.img'
volume=openwrt-first-boot.raw
size=$(stat -c '%s' "$template") &&
  labvirsh vol-create-as default "$volume" "$size" --format raw &&
  labvirsh vol-upload "$volume" "$template" --pool default
```

Proceed after a successful upload. If the upload fails, the new volume may be incomplete. Verify that it is the unused volume from this attempt before removing it and retrying.

```sh
volume_path=$(labvirsh vol-path --pool default "$volume")
printf '%s\n' "$volume_path"
```

Compare this path with the `<source file='…'/>` in `libvirt/first-boot-domain.xml`. Set the XML to the returned file path if the pool lives elsewhere. The tested host used `/var/lib/libvirt/images/openwrt-first-boot.raw`. A portable launcher can resolve this at runtime. QEMU needs read/write access to this volume. On the reference machine the new disk came up `root:root` with mode 0600. If yours does too, identify the KVM service UID and inspect the volume before the first launch:

```sh
labvirsh capabilities | sed -n '/<model>dac<\/model>/,/<\/secmodel>/p'
id -u libvirt-qemu
sudo stat -c '%U %G %a %n' "$volume_path"
```

If the KVM baselabel UID matches the non-root UID of `libvirt-qemu`, the path is the disposable volume from this step, and its owner is `root:root`, use `sudo chown --from=root:root -- libvirt-qemu "$volume_path"`. This keeps the existing 0600 mode.

## Boot and verify SSH

```sh
labvirsh create libvirt/first-boot-domain.xml &&
  labvirsh domstate openwrt-first-boot &&
  ip -4 route get 192.168.1.1
```

Expect `running` and a route with `dev virbr-owrt src 192.168.1.2`. Once OpenWrt has started its SSH service:

```sh
ssh -i "$HOME/.ssh/openwrt-lab/id_ed25519" \
  -o IdentitiesOnly=yes -o PreferredAuthentications=publickey \
  -o UserKnownHostsFile="$HOME/.ssh/openwrt-lab/known_hosts" \
  -o HostKeyAlias=openwrt-first-boot -o ConnectTimeout=5 \
  root@192.168.1.1 'cat /etc/openwrt_release'
```

Acceptance is `DISTRIB_RELEASE='25.12.6'` and `DISTRIB_TARGET='x86/64'` over authenticated SSH. An early connection refusal occurred on the reference host before SSH became ready. A rebuilt guest can have a new SSH host key. Verify the fingerprint through the VM console before updating the lab-specific known-hosts entry.

## Add a temporary port

This example attaches a second VirtIO interface to a dedicated layer-2 segment. The first interface keeps management connectivity. Run each creation once and proceed only on success.

```sh
labvirsh net-create /dev/stdin <<'XML'
<network>
  <name>owrt-port1</name>
  <bridge name='virbr-owrt-p1'/>
</network>
XML
labvirsh attach-interface openwrt-first-boot network owrt-port1 \
  --model virtio --mac 52:54:00:20:00:01 --live
labvirsh domiflist openwrt-first-boot
```

From the guest console, use `ip link show` and match the MAC on both sides. The live attachment lasts for the running instance. To recreate it at boot, declare the segment and a corresponding `<interface>` with that MAC in the lab topology. A second client or namespace on the segment is needed for a traffic test. To undo this example while the guest is running:

```sh
labvirsh detach-interface openwrt-first-boot network \
  --mac 52:54:00:20:00:01 --live &&
  labvirsh net-destroy owrt-port1
```

## End a lab session

If you created the optional port network, detach its NIC and stop that network using the previous section. The reference management network and domain are transient. The writable volume persists separately. To stop this instance, run `poweroff` **inside the OpenWrt console**. Confirm the domain disappears from `labvirsh list --all`. Then stop `openwrt-lab` once its guests are down:

```sh
labvirsh list --all
labvirsh net-destroy openwrt-lab
```

To retain changes for a later boot, keep the writable volume. To reset the lab completely, first confirm that the domain is gone and no other guest references its volume. This command permanently discards this instance's disk:

```sh
labvirsh vol-delete openwrt-first-boot.raw --pool default
```

The host's default pool, other guests, prepared template and operator key are shared or reusable resources. A future whole-lab teardown should target only the resources created for that lab.

## Observed host-specific behavior

- **Appliance kernel.** On the test host, supermin could select its kernel but could not read the file under `/boot`. A readable copy extracted from the matching Ubuntu kernel package, selected with `SUPERMIN_KERNEL` and matching `SUPERMIN_MODULES`, enabled guestfish. This affects disk preparation. A different host may work with its defaults.
- **QEMU disk access.** Check the pool's actual path, service UID and file permissions if the monitor reports `Permission denied`. The reference volume was owned by the configured QEMU account with mode 0600. That account could open it read/write. The successful domain definition used `type='file'` and an explicit source path. The underlying reason the pool-volume declaration failed on that workstation remains unconfirmed.
