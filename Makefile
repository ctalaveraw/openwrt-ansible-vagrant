.PHONY: bootstrap check

bootstrap:
	sh scripts/bootstrap-ansible.sh

check: bootstrap
	.venv/bin/ansible -i ansible/inventory.yml lab_hosts -m ansible.builtin.ping

host-check:
	vagrant --version
	vagrant plugin list | grep -E '^vagrant-libvirt[[:space:]]'
	virsh -c qemu:///system list --all
	virsh -c qemu:///system domcapabilities --virttype kvm >/dev/null
