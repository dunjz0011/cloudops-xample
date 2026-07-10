#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ANSIBLE_DIR="$ROOT_DIR/onprem/ansible"

required_files=(
  "$ANSIBLE_DIR/ansible.cfg"
  "$ANSIBLE_DIR/inventory/hosts.ini"
  "$ANSIBLE_DIR/inventory/group_vars/all.yml"
  "$ANSIBLE_DIR/inventory/group_vars/control.yml"
  "$ANSIBLE_DIR/playbooks/bootstrap.yml"
  "$ANSIBLE_DIR/playbooks/site.yml"
  "$ANSIBLE_DIR/roles/common/tasks/main.yml"
  "$ANSIBLE_DIR/roles/hardening/tasks/main.yml"
  "$ANSIBLE_DIR/roles/dns/tasks/main.yml"
)

for file in "${required_files[@]}"; do
  [[ -f "$file" ]] || {
    echo "Missing required file: $file"
    exit 1
  }
done

cd "$ANSIBLE_DIR"

if command -v yamllint >/dev/null 2>&1; then
  yamllint .
else
  echo "SKIP yamllint: command not found"
fi

if command -v ansible-inventory >/dev/null 2>&1; then
  ansible-inventory --list >/dev/null
else
  echo "SKIP ansible-inventory: command not found"
fi

if command -v ansible-playbook >/dev/null 2>&1; then
  ansible-playbook playbooks/bootstrap.yml --syntax-check
  ansible-playbook playbooks/site.yml --syntax-check
else
  echo "SKIP ansible-playbook: command not found"
fi

if command -v ansible-lint >/dev/null 2>&1; then
  ansible-lint .
else
  echo "SKIP ansible-lint: command not found"
fi
