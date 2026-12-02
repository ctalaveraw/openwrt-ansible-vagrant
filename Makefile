.PHONY: bootstrap check

bootstrap:
	sh scripts/bootstrap-ansible.sh

check: bootstrap
	.venv/bin/ansible -i ansible/inventory.yml lab_hosts -m ansible.builtin.ping

.PHONY: baseline host-check

baseline: bootstrap
	.venv/bin/ansible-playbook -i ansible/inventory.yml ansible/baseline.yml --ask-become-pass

host-check:
	vagrant --version
	vagrant plugin list | grep -E '^vagrant-libvirt[[:space:]]'
	virsh -c qemu:///system list --all
	virsh -c qemu:///system domcapabilities --virttype kvm >/dev/null

.PHONY: ssh-identity

ssh-identity: bootstrap
	.venv/bin/ansible-playbook -i ansible/inventory.yml ansible/ssh-identity.yml

.PHONY: fetch-image

fetch-image: bootstrap
	.venv/bin/ansible-playbook -i ansible/inventory.yml ansible/fetch-image.yml

.PHONY: prepare-image

prepare-image: ssh-identity
	.venv/bin/ansible-playbook -i ansible/inventory.yml ansible/fetch-image.yml -e prepare_guest_image=true

.PHONY: fetch-noble

fetch-noble: bootstrap
	.venv/bin/ansible-playbook -i ansible/inventory.yml ansible/fetch-noble.yml

.PHONY: nested-baseline

nested-baseline: bootstrap
	.venv/bin/ansible-playbook -i ansible/nested-inventory.yml ansible/nested-baseline.yml
