.PHONY: bootstrap check

bootstrap:
	sh scripts/bootstrap-ansible.sh

check: bootstrap
	.venv/bin/ansible -i ansible/inventory.yml lab_hosts -m ansible.builtin.ping
