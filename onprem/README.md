# On-Prem DevOps Homelab

Lộ trình học DevOps on-prem trên VMware homelab (8 VM Ubuntu). Xem thiết kế tổng:
`../docs/superpowers/specs/2026-07-09-onprem-devops-homelab-design.md`.

## Giai đoạn 0 — Provisioning (Ansible)

Provision nền tảng cho cả 8 VM: user, firewall, hardening, NTP, DNS nội bộ.

### Chuẩn bị (một lần, trên node control)

```bash
sudo apt update && sudo apt install -y ansible
cd onprem/ansible
pip install -r requirements.txt        # hoặc pipx
ansible-galaxy collection install ansible.posix community.general
```

Sửa `inventory/hosts.ini` — thay IP thật. Sửa `inventory/group_vars/all.yml`
— đặt `dns_server_ip` = IP thật của control.

### Chạy

```bash
# 1. Bootstrap user devops (đăng nhập bằng user init, ví dụ ubuntu)
ansible-playbook playbooks/bootstrap.yml -u ubuntu -k -K

# 2. Provision toàn bộ (đăng nhập bằng devops)
ansible-playbook playbooks/site.yml

# 3. Kiểm idempotency — chạy lại, phải changed=0
ansible-playbook playbooks/site.yml
```

Chi tiết vận hành + xác minh: xem `docs/onprem-runbook.md`.
