# On-Prem DevOps Homelab — Design

**Date:** 2026-07-09
**Status:** Approved
**Author:** brainstorming session

## Purpose

Dựng một "datacenter mini" trên VMware homelab để học đủ vòng đời DevOps on-prem:
từ provisioning hạ tầng (Ansible) đến triển khai microservices qua GitOps. Dự án
này là bản đồ tổng của lộ trình 6 giai đoạn, và đặc tả chi tiết **Giai đoạn 0
(Provisioning & nền tảng)** để triển khai ngay.

Mục tiêu học: nắm vững những mảng mà cloud làm hộ nhưng on-prem phải tự làm —
storage phân tán, networking nội bộ, load balancing/HA, private registry, secrets,
backup/DR. Người học đã có nền Linux/DevOps trên trung cấp, học on-prem trước rồi
mới sang cloud (dự án AWS cùng repo).

## Bối cảnh

- **Nền tảng:** VMware homelab. Host: AMD Ryzen 7 7700 (8C/16T), 32GB RAM.
- **VM:** ~10 Ubuntu server có sẵn, IP tĩnh trong LAN.
- **Source code:** GitHub. CI/CD dùng GitHub Actions (nhất quán với dự án cloud).
- **Registry:** Harbor tự host **trong** k3s cluster (dùng Longhorn + Kong).
- **GitOps:** ArgoCD (có web UI để nhìn thấy sync/drift).
- **Repo:** thêm thư mục `onprem/` vào repo hiện tại (cạnh dự án cloud `infra/`, `apps/`).

## Phân bổ VM (~24GB RAM, chừa ~8GB cho host)

| VM | Vai trò | vCPU | RAM | Disk phụ |
|----|---------|------|-----|----------|
| `control` | Ansible control node + dnsmasq (DNS nội bộ) | 2 | 2GB | — |
| `k3s-server-1` | k3s control plane (etcd) | 2 | 3GB | — |
| `k3s-server-2` | k3s control plane (HA học tập) | 2 | 3GB | — |
| `k3s-agent-1` | worker + Longhorn | 2 | 4GB | +30GB |
| `k3s-agent-2` | worker + Longhorn | 2 | 4GB | +30GB |
| `k3s-agent-3` | worker + Longhorn | 2 | 4GB | +30GB |
| `lb-1` | HAProxy + keepalived (VIP) | 1 | 1GB | — |
| `db-1` | PostgreSQL + restic (backup) | 2 | 3GB | — |

Ghi chú:
- 2 control plane **không** đủ HA thật (etcd cần số lẻ ≥3) — đủ để *học* khái niệm
  HA mà không tốn VM. Nâng lên 3 khi muốn HA thật.
- Disk phụ 30GB trên mỗi agent dành riêng cho Longhorn, tránh đầy ổ hệ thống.
- Còn dư RAM để bật thêm `lb-2` (học failover keepalived) khi cần.

## Kiến trúc mạng & storage

### Mạng nội bộ

```
Internet ─ (không expose, homelab kín)
                │
         [lb-1: HAProxy + keepalived]
              VIP: k3s API server
              VIP: ingress
                │
   ┌────────────┼────────────┐
k3s-server-1/2          k3s-agent-1/2/3
                │
         [MetalLB L2] cấp IP LAN cho Service type=LoadBalancer
                │
         [Kong Gateway] ← API Gateway cho microservices
```

- **DNS nội bộ:** `dnsmasq` trên `control` phân giải `*.lab.local` — tránh nhớ IP.
- **VIP qua keepalived:** `lb-1` giữ virtual IP cho k3s API + ingress.
- **MetalLB (L2):** cấp IP thật trong LAN cho Service K8s — thay thế ELB cloud.
- **Kong:** đứng sau MetalLB, làm API Gateway (routing, rate limit, JWT auth).

### Storage

- **Longhorn** chạy trong cluster, dùng disk phụ trên 3 agent, replica factor 3,
  có web UI xem volume/replica/snapshot. Thay thế NFS; sát production hơn.
- **PostgreSQL trên `db-1`** (ngoài cluster): học tự vận hành DB thật, backup bằng
  `pg_dump` + `restic`. App trong cluster kết nối qua DNS nội bộ.
- **Vì sao DB ngoài cluster:** học rõ ranh giới "stateful nên tách khỏi orchestrator".
  Giai đoạn nâng cao có thể migrate DB vào Longhorn để so sánh trực tiếp.

## Lộ trình 6 giai đoạn

Mỗi giai đoạn là một dự án hoàn chỉnh với spec + plan riêng. Dựng lên → thực hành →
sang giai đoạn sau. Spec này chỉ triển khai chi tiết Giai đoạn 0.

### Giai đoạn 0 — Provisioning & nền tảng *(chi tiết bên dưới)*
Ansible từ `control` cấu hình cả 8 VM: user, SSH key, sudo, firewall, hardening,
NTP, package baseline, hostname, `/etc/hosts`. `dnsmasq` làm DNS nội bộ.

### Giai đoạn 1 — k3s cluster + networking
Cài k3s HA (2 server + 3 agent) qua Ansible, tắt Traefik/servicelb mặc định.
HAProxy + keepalived trên `lb-1` làm VIP cho k3s API. MetalLB (L2) cấp IP LAN.

### Giai đoạn 2 — Storage + Database
Longhorn (3 agent, replica 3) + web UI. PostgreSQL trên `db-1` + backup
`pg_dump`+`restic`.

### Giai đoạn 3 — Microservices + API Gateway
3 service: `auth-service`, `api-service`, `worker-service` + RabbitMQ/NATS cho
async. Kong Gateway (routing, rate limit, JWT auth) sau MetalLB.

### Giai đoạn 4 — GitOps + CI/CD + Registry
Source trên GitHub. GitHub Actions build image → đẩy về **Harbor** (chạy trong
cluster, dùng Longhorn + Trivy scan). ArgoCD trong cluster sync manifest từ GitHub,
thấy drift/sync trên UI. Luồng khép kín: push git → build → Harbor → ArgoCD → k3s.

### Giai đoạn 5 — Observability + Secrets + Backup
Prometheus + Grafana + Alertmanager (metrics/alert). Loki (log tập trung). Vault
(secrets) + cert-manager (PKI nội bộ). Velero (backup cluster) + kiểm chứng restore.

## Cấu trúc repo (Giai đoạn 0)

```
onprem/
  ansible/
    inventory/
      hosts.ini              # 8 VM, nhóm theo vai trò
      group_vars/
        all.yml              # biến chung: domain lab.local, NTP...
        k3s_servers.yml
        k3s_agents.yml
    roles/
      common/                # user, ssh, sudo, packages, hostname
      hardening/             # ufw/nftables, fail2ban, ssh hardening
      dns/                   # dnsmasq trên control node
    playbooks/
      site.yml               # playbook tổng, gọi mọi role
      bootstrap.yml          # chạy lần đầu (tạo user, đẩy key)
    ansible.cfg
  docs/
    onprem-runbook.md        # lệnh vận hành từng giai đoạn
  README.md                  # hướng dẫn khởi động
```

Các giai đoạn sau thêm `onprem/k3s/`, `onprem/apps/`, `onprem/gitops/`...

## Giai đoạn 0 — chi tiết triển khai

### Bước tiền đề (người dùng làm thủ công, có hướng dẫn)
- Đảm bảo 8 VM chạy, có IP tĩnh, `control` SSH được tới 7 VM còn lại bằng key.
- Điền IP thật vào `inventory/hosts.ini`.

### Ansible tự động hóa
1. **`bootstrap.yml`** — tạo user `devops`, đẩy SSH key, cấp sudo nopasswd.
2. **`common` role** — set hostname, cập nhật `/etc/hosts`, cài package nền
   (curl, vim, htop, chrony), bật NTP.
3. **`hardening` role** — `ufw` mặc định deny inbound + allow SSH/dịch vụ cần thiết,
   `fail2ban`, tắt SSH root login + password auth.
4. **`dns` role** — `dnsmasq` trên `control` phân giải `*.lab.local`, các VM trỏ
   resolver về `control`.

### Phạm vi (YAGNI)
- **Không** cài docker/container runtime ở Giai đoạn 0 — k3s tự lo containerd ở
  Giai đoạn 1.
- Giữ Giai đoạn 0 gọn đúng phạm vi nền tảng.

## Kiểm thử & xác minh (Giai đoạn 0)

Vì đây là Ansible/hạ tầng, "test" = xác minh trạng thái server đúng mong đợi.

1. **Idempotency check** — chạy `site.yml` lần hai, khẳng định `changed=0`. Thước đo
   vàng của Ansible.
2. **`--check` mode** — dry-run trước khi apply thật.
3. **Verify tasks** — dùng `assert`/`command` tự kiểm: SSH root tắt, `ufw` active,
   `dnsmasq` chạy, NTP đồng bộ.
4. **Smoke test thủ công** (ghi trong runbook):
   - `ansible all -m ping` → tất cả VM trả pong
   - `dig k3s-server-1.lab.local @control` → phân giải đúng IP
   - `ssh root@<vm>` → bị từ chối
   - `sudo ufw status` → đúng rule

**Bỏ qua ở Giai đoạn 0:** Molecule (framework test role Ansible) — sát chuẩn công
nghiệp nhưng nặng cho người mới. Idempotency + assert là đủ; cân nhắc Molecule ở
giai đoạn sau.

**Ranh giới thực thi:** Claude viết code Ansible + hướng dẫn/runbook. **Người dùng**
chạy `ansible-playbook` lên homelab (Claude không SSH được vào VMware của người
dùng), rồi báo lại kết quả nếu có lỗi.

## Tiêu chí hoàn thành Giai đoạn 0

- `ansible-playbook playbooks/site.yml` chạy xanh toàn bộ.
- Chạy lại lần 2 **idempotent** (`changed=0`).
- Từ bất kỳ VM nào `ping k3s-server-1.lab.local` phân giải được.
- SSH root bị chặn, `ufw status` đúng cấu hình.
