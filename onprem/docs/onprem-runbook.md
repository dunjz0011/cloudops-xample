# On-Prem Runbook — Giai đoạn 0

## Kiểm tra tĩnh (chạy trên control, không cần apply)

```bash
cd onprem/ansible
ansible-inventory --list >/dev/null && echo INVENTORY_OK
ansible-playbook playbooks/site.yml --syntax-check
yamllint .
ansible-lint playbooks/site.yml playbooks/bootstrap.yml
```

## Dry-run trước khi apply thật

```bash
ansible-playbook playbooks/site.yml --check --diff
```

Xem trước thay đổi mà không tác động hệ thống.

## Apply

```bash
# Lần đầu: tạo user devops
ansible-playbook playbooks/bootstrap.yml -u ubuntu -k -K

# Provision
ansible-playbook playbooks/site.yml
```

## Xác minh idempotency (thước đo vàng)

```bash
ansible-playbook playbooks/site.yml
```

Kỳ vọng: PLAY RECAP có `changed=0` trên mọi host. Nếu còn `changed>0`, task đó
chưa idempotent — kiểm tra lại.

## Smoke test thủ công

```bash
# Tất cả host trả pong
ansible all_nodes -m ping

# DNS nội bộ phân giải (chạy trên control)
dig +short k3s-server-1.lab.local @127.0.0.1     # -> IP của k3s-server-1

# DNS từ một client (sau khi resolver trỏ về control)
ssh devops@k3s-agent-1 'dig +short db-1.lab.local'

# SSH root bị từ chối
ssh root@k3s-server-1        # -> Permission denied

# ufw đúng rule
ssh devops@k3s-server-1 'sudo ufw status'   # -> Status: active, 22/tcp ALLOW
```

## Sự cố thường gặp

- **Tự khóa SSH sau khi bật ufw:** role `hardening` mở cổng SSH TRƯỚC khi bật ufw.
  Nếu vẫn kẹt, vào console VMware, `sudo ufw allow 22/tcp`.
- **`site.yml` báo unreachable:** kiểm tra `bootstrap.yml` đã chạy chưa (user devops
  + key). Thử `ansible all_nodes -m ping -u devops`.
- **DNS client không phân giải:** kiểm tra `systemd-resolved` đã restart và
  `resolvectl status` trỏ DNS về IP control.
