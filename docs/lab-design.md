# Disposable lab topology

## Start with sibling guests

Run the controller on the laptop. Run each OpenWrt router and optional Linux client or services VM directly on the same libvirt host. Ansible can manage all guests over the lab management network. A second Ubuntu VM only needs to exist when the exercise calls for a client, controller, or service inside the lab.

### Who owns what

| Object | Current owner | Proposed owner when Terraform is introduced |
| --- | --- | --- |
| Host packages, libvirt access and image-building tools | Ansible host baseline | Ansible host baseline |
| Controller SSH identity and prepared image | Ansible and the image helper | Ansible and the image helper |
| Lab networks, VM definitions, attached NICs, MACs and writable guest volumes | Operator via libvirt | One Terraform root configuration and state per disposable lab on a given hypervisor |
| OpenWrt hostname, logical interfaces, bridge membership, VLANs, DHCP and firewall | OpenWrt configuration | Ansible over SSH |
| Start, stop and verify a lab | Operator follows the first-boot runbook | Make calls the infrastructure and configuration steps |

A VM interface spans two layers. The hypervisor attaches a NIC to a segment and assigns a stable MAC. OpenWrt configures the matching guest interface as a trunk, access port or routed interface. Keep one lifecycle owner per libvirt object. The current baseline includes Vagrant for experiments. If Vagrant is used for a separate lab, give that lab its own resources.

## Add another router

Example desired topology for a future multi-router feature:

| Node | Writable volume | Management address | Additional segment |
| --- | --- | --- | --- |
| r1 | lab-r1.raw | 192.168.77.11/24 | transit-a |
| r2 | lab-r2.raw | 192.168.77.12/24 | transit-a |

Choose an unused subnet for the host and set its bridge address, such as 192.168.77.1/24. The current first-boot example only owns a /30 and uses the image's factory LAN address.

1. Allocate unique domain and disk names, MACs, management IPs and SSH host aliases. Create one writable volume per node from the unbooted template.
2. Set a distinct hostname and management address for each guest before connecting them to the same management segment, or bootstrap each on a separate segment. Two stock OpenWrt guests both claim 192.168.1.1 and can both serve DHCP.
3. Attach the management NIC and the transit NIC. Choose a single DHCP authority per broadcast domain. Keep links used to test DHCP separate from the operator's management path.
4. Wait for authenticated SSH to return the expected release on both routers. Match NICs by MAC in each guest, configure the transit addresses with Ansible and verify traffic over the intended link.

For example, a future topology input could look like this. Today the repository still uses the single-node XML and manual first-boot commands.

```yaml
nodes:
  r1:
    management_ip: 192.168.77.11
    interfaces:
      - {network: mgmt, mac: "52:54:00:77:01:01"}
      - {network: transit-a, mac: "52:54:00:77:01:02"}
  r2:
    management_ip: 192.168.77.12
    interfaces:
      - {network: mgmt, mac: "52:54:00:77:02:01"}
      - {network: transit-a, mac: "52:54:00:77:02:02"}
```

With Terraform, a map of nodes keyed by stable names such as r1 and r2 can create the domain and volume resources with `for_each`. Network and volume references express dependencies. Export node addresses or names for Ansible inventory. Keep the state outside the disposable guests and out of Git. Existing manually created libvirt objects require a deliberate import or a separate new lab.

## Whole-lab teardown

A per-lab Terraform state can track all sibling guests, writable disks and private networks. Review a destroy plan, then apply it for that specific lab. Supply shared objects such as the system storage pool and verified base image as inputs. Teardown consumes the instance disks, so export any configuration worth keeping first. Verify that the lab domains, volumes and networks have disappeared and that operator credentials and shared host resources remain available.

## When nesting is useful

Choose a nested layout to test an entire disposable virtualization host. The outer hypervisor runs a Noble VM, an Ansible baseline prepares libvirt inside it, and an inner libvirt instance runs the OpenWrt guests. This needs nested KVM exposed to the Noble VM, including usable /dev/kvm, plus a management path for the controller.

Keep the outer host provisioning and inner lab lifecycle in separate stages. If both use Terraform, keep both states on the external controller or a durable backend. Create the parent, configure it, then create the children. Destroy the children while the inner libvirt API is reachable, then destroy the parent and its disposable storage. A controller VM that only runs Ansible can instead be a sibling of the routers and needs no nested KVM.

[Terraform state](https://developer.hashicorp.com/terraform/language/state) · [Destroy planning](https://developer.hashicorp.com/terraform/cli/commands/plan) · [Nested KVM](https://docs.kernel.org/virt/kvm/x86/running-nested-guests.html)
