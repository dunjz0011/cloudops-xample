# Hướng dẫn triển khai Giai đoạn 1-5 (onprem homelab)

Tài liệu này để bàn giao cho công cụ khác (Codex) tiếp tục code sau khi Giai đoạn 0
(Ansible provisioning) đã xong. Tham khảo thiết kế tổng ở
`docs/superpowers/specs/2026-07-09-onprem-devops-homelab-design.md`.

**Nhánh hiện tại:** `worktree-onprem-phase0-provisioning` (đã push lên origin, chưa
merge vào `main`). Nên tiếp tục code trên nhánh này hoặc tạo nhánh mới rẽ từ đây —
đừng rẽ từ `main` vì `main` chưa có code Ansible.

**Biến đã pin sẵn trong `onprem/ansible/inventory/group_vars/all.yml`** (dùng luôn,
đừng đổi trừ khi có lý do):
```yaml
k3s_version: v1.36.2+k3s1
metallb_version: v0.16.0
cluster_api_vip: 192.168.1.31
metallb_ip_range: 192.168.1.61-192.168.1.70
lan_subnet: 192.168.1.0/24
```

## Quy ước dùng chung (giữ nhất quán với Giai đoạn 0)

- **Cấu trúc role:** `onprem/ansible/roles/<tên>/{tasks,handlers,templates}/main.yml`.
- **Playbook riêng theo phase:** đừng nhồi hết vào `site.yml` (đó là baseline OS của
  Giai đoạn 0). Mỗi giai đoạn mới tạo 1 playbook riêng trong `onprem/ansible/playbooks/`,
  ví dụ `k3s.yml`, `storage.yml`, `microservices.yml`, `gitops.yml`, `observability.yml`.
- **Pin version chính xác** cho mọi binary/chart/image tải từ ngoài (không dùng `latest`).
  Khai báo version trong `group_vars/all.yml`, không hardcode trong task.
- **Idempotency là tiêu chí bắt buộc** — chạy lại playbook lần 2 phải `changed=0`
  (hoặc gần 0 với task vốn không thể idempotent như `kubectl apply`, chấp nhận được).
- **Mỗi playbook kết thúc bằng khối verify** (theo mẫu `site.yml` của Giai đoạn 0):
  dùng `assert` để tự kiểm tra trạng thái đúng mong đợi, không chỉ tin task "ok".
- **ufw:** nếu mở port mới cho service nào, viết rule ufw ngay trong role của service
  đó (đừng tách riêng thành role "firewall" chung) — dễ theo dõi port nào phục vụ gì.
  Scope theo `{{ lan_subnet }}` khi chỉ có traffic nội bộ giữa các node, không mở ra
  toàn Internet.
- **Cập nhật `onprem/docs/onprem-runbook.md`** thêm mục cho từng giai đoạn (lệnh chạy,
  smoke test) — đừng tạo file runbook riêng cho mỗi phase, giữ 1 file duy nhất.
- **Ranh giới thực thi:** Codex/Claude chỉ viết code + runbook. Người dùng tự chạy
  `ansible-playbook` / `kubectl` / `helm` lên homelab thật (không ai có SSH access).
- **Giữ đúng phạm vi (YAGNI):** đừng cài thêm thứ chưa cần ở giai đoạn hiện tại (ví dụ
  đừng cài Helm/kubectl config nâng cao ở Phase 1 nếu Phase 2 mới cần).

---

## Giai đoạn 1 — k3s cluster + networking

**Mục tiêu:** 2 k3s server (control plane) + 3 k3s agent (worker) chạy HA học tập,
HAProxy+keepalived làm VIP cho k3s API, MetalLB cấp IP LAN cho Service LoadBalancer.

**Roles cần tạo:**
- `k3s_server` — cài k3s server qua `get.k3s.io` (pin `INSTALL_K3S_VERSION={{ k3s_version }}`),
  tắt Traefik + servicelb (`--disable traefik --disable servicelb`), server đầu tiên
  init cluster, server thứ 2 join bằng `--server https://{{ cluster_api_vip }}:6443`
  và token lấy từ server 1 (dùng `ansible.builtin.slurp` hoặc `fetch`/`copy` để truyền
  token qua control node, không hardcode token).
- `k3s_agent` — cài k3s agent, join qua VIP `{{ cluster_api_vip }}:6443` + token.
- `loadbalancer` — HAProxy (backend là 2 IP k3s_servers, port 6443, mode tcp) +
  keepalived (VIP `{{ cluster_api_vip }}` trên `lb-1`; nếu có `lb-2` trong tương lai
  thì có failover, hiện tại 1 node vẫn cấu hình keepalived để sẵn cho mở rộng).
- `metallb` — không cài qua apt, mà `kubectl apply` manifest native
  (`https://raw.githubusercontent.com/metallb/metallb/{{ metallb_version }}/config/manifests/metallb-native.yaml`),
  sau đó apply `IPAddressPool` + `L2Advertisement` CR dùng `{{ metallb_ip_range }}`.
  Role này chạy trên 1 k3s_server (dùng `kubectl` với kubeconfig `/etc/rancher/k3s/k3s.yaml`).

**ufw cần mở (thêm vào role tương ứng):**
- k3s server: 6443/tcp (API), 2379-2380/tcp (etcd, scope `lan_subnet`), 10250/tcp (kubelet)
- Tất cả node cluster: 8472/udp (flannel VXLAN, scope `lan_subnet`)
- MetalLB: 7946/tcp+udp (memberlist, scope `lan_subnet`)
- lb-1: 6443/tcp (haproxy frontend), keepalived dùng VRRP (protocol 112, scope `lan_subnet`)

**Playbook:** `playbooks/k3s.yml` — thứ tự: `loadbalancer` → `k3s_server` (server 1
trước, server 2 sau join) → `k3s_agent` → `metallb`.

**Verify:**
- `kubectl get nodes` trên control → đủ 5 node `Ready`.
- Tắt `k3s-server-1`, VIP vẫn trả lời (`curl -k https://{{ cluster_api_vip }}:6443`) —
  xác nhận HAProxy route sang server 2 (etcd chỉ 2 node nên cluster có thể mất quorum
  viết, nhưng API đọc vẫn phải phản hồi — ghi rõ giới hạn này trong runbook).
- Tạo Service `type=LoadBalancer` test, xác nhận nhận IP trong dải `metallb_ip_range`.
- Chạy lại `k3s.yml` — các task cài đặt phải `changed=0` (trừ `kubectl apply`).

---

## Giai đoạn 2 — Storage + Database

**Mục tiêu:** Longhorn trong cluster (3 agent, replica 3), PostgreSQL ngoài cluster
trên `db-1` + backup restic.

**Trong cluster (Longhorn) — dùng Helm, không dùng Ansible để quản lý resource K8s:**
- Thêm role `longhorn_prereqs` (Ansible) — cài package Longhorn cần trên 3 agent
  (`open-iscsi`, `nfs-common`), format+mount disk phụ 30GB (`/dev/sdb` hoặc tên tương
  ứng VM) vào `/var/lib/longhorn`.
- Cài Longhorn bằng Helm chart (`longhorn/longhorn`, pin version cụ thể) — có thể chạy
  qua Ansible `kubernetes.core.helm` module hoặc ghi lệnh `helm install` vào runbook
  cho người dùng tự chạy (khuyến nghị: Ansible `kubernetes.core.helm` để nhất quán
  automation, cần cài collection `kubernetes.core` + `helm` binary trên control node).
- Set Longhorn làm `StorageClass` default (hoặc giữ default cũ tùy — quyết định rõ
  trong runbook để Phase 3 dùng đúng storageClassName).

**Ngoài cluster (PostgreSQL trên `db-1`):**
- Role `postgres` — cài `postgresql` (pin major version, ví dụ 16), tạo database +
  user cho app dùng ở Phase 3 (tên db/user đặt trong `group_vars`, password qua
  Ansible Vault — **không commit plaintext password**, hướng dẫn `ansible-vault create
  group_vars/db_secrets.yml` trong runbook).
  ufw: mở 5432/tcp chỉ scope `lan_subnet` (không public).
- Role `postgres_backup` — cài `restic`, cron job chạy `pg_dump` → `restic backup`
  định kỳ (systemd timer, không dùng cron truyền thống để dễ log qua journalctl).
  Repository restic backend: local disk trên `db-1` giai đoạn này là đủ (nói rõ trong
  runbook: nâng cấp sang remote backend — S3/MinIO — là cải tiến giai đoạn sau, không
  scope ở đây).

**Verify:**
- Tạo PVC test dùng Longhorn StorageClass, viết file vào pod, xóa pod tạo lại — data
  còn. Kill 1 replica pod Longhorn — volume vẫn healthy (đủ 2 replica còn lại), tự
  rebuild replica thứ 3.
- `psql` connect từ 1 node trong cluster tới `db-1` qua DNS `db-1.lab.local`.
- Restore thử: `restic restore` bản backup gần nhất vào thư mục tạm, `pg_restore`
  kiểm tra dữ liệu đọc được.

---

## Giai đoạn 3 — Microservices + API Gateway

**Mục tiêu:** 3 service (`auth-service`, `api-service`, `worker-service`) port từ
`apps/backend` hiện có + message queue cho async, Kong Gateway đứng sau MetalLB.

**Code ứng dụng (không phải Ansible):**
- Trong `onprem/apps/` (thư mục mới), tách `apps/backend` hiện tại thành 3 service
  nhỏ hơn theo trách nhiệm, mỗi service có `Dockerfile` riêng. Nếu tách hoàn toàn
  service tốn công không cần thiết ở giai đoạn học tập, có thể giữ 1 codebase nhưng
  build 3 image từ 3 entrypoint khác nhau — quyết định tùy độ phức tạp thực tế của
  `apps/backend`, đừng over-engineer nếu app hiện tại đơn giản.
- Build image local (chưa cần registry — Harbor tới Phase 4), push tạm lên Docker Hub
  hoặc load trực tiếp vào containerd của node qua `k3s ctr images import` để test
  trong giai đoạn này (image ephemeral tạm, sẽ đổi qua Harbor ở Phase 4).

**Message queue:**
- Cài RabbitMQ (đơn giản hơn NATS cho người mới, có management UI trực quan để học)
  bằng Helm chart official, namespace riêng `messaging`.

**K8s manifests (viết tay, chưa cần Helm cho app của mình — Helm dành cho
third-party chart như Kong/RabbitMQ):**
- `Deployment` + `Service` (ClusterIP) cho từng service, dùng env var trỏ tới
  PostgreSQL (`db-1.lab.local`) và RabbitMQ.
- Đặt manifest vào `onprem/k8s/microservices/` (thư mục mới, thuần YAML, KHÔNG dùng
  Ansible để apply — dùng `kubectl apply -k` với `kustomization.yaml` cho gọn).

**Kong Gateway:**
- Cài qua Helm chart `kong/kong`, mode DB-less (dùng declarative config YAML, không
  cần Postgres riêng cho Kong — tránh nhầm với Postgres của Phase 2).
- `Service` Kong đặt `type=LoadBalancer` → nhận IP từ MetalLB.
- Khai báo route: `/auth` → auth-service, `/api` → api-service (worker-service không
  cần route HTTP nếu nó chỉ consume queue).
- Bật rate-limiting plugin + JWT auth plugin qua Kong declarative config (không cần
  Kong Admin API nếu dùng DB-less — khai báo hết trong 1 file YAML, dễ version control).

**Verify:**
- `curl http://<kong-lb-ip>/auth/health` → 200.
- Vượt rate limit → nhận 429.
- Gọi endpoint cần JWT không kèm token → 401.
- Publish message test lên RabbitMQ, xác nhận `worker-service` log nhận được.

---

## Giai đoạn 4 — GitOps + CI/CD + Registry

**Mục tiêu:** Harbor (registry) trong cluster, GitHub Actions build+push image,
ArgoCD sync từ Git.

**Harbor:**
- Helm chart `harbor/harbor`, `persistence` dùng Longhorn StorageClass (Phase 2).
  Bật Trivy scanner (đi kèm chart, chỉ cần enable flag).
- `Service` Harbor core `type=LoadBalancer` (MetalLB) hoặc qua Kong route
  `harbor.lab.local` — chọn 1 trong 2, khuyến nghị route qua Kong để nhất quán, tránh
  chiếm thêm IP MetalLB.
- Tạo project + robot account cho CI push image (không dùng admin account cho CI).

**GitHub Actions (`.github/workflows/onprem-build.yml`):**
- Trigger: push vào `onprem/apps/**`.
- Build Docker image từng service, tag theo git SHA, push vào Harbor.
  **Vấn đề cần giải quyết:** Harbor chạy trong homelab, GitHub Actions runner (cloud)
  không SSH/route được vào LAN nội bộ trừ khi mở port forward trên router (rủi ro bảo
  mật) hoặc dùng **self-hosted runner** (agent GitHub Actions cài trên 1 VM trong
  homelab, ví dụ chạy trên `control`). Khuyến nghị self-hosted runner — nói rõ trong
  runbook đây là lựa chọn bắt buộc cho kiến trúc "kín" của homelab, không public IP.

**ArgoCD:**
- Helm chart `argo/argo-cd`.
- `Service` ArgoCD UI qua Kong route hoặc MetalLB riêng (tương tự Harbor, ưu tiên Kong).
- Tạo `Application` CR trỏ tới thư mục `onprem/k8s/microservices/` trong Git repo này
  (chính repo `cloudops-xample`), branch cố định hoặc theo tag.
- Luồng khép kín: push code → Action build+push Harbor → cập nhật tag image trong
  manifest Git (Action tự commit lại tag mới hoặc dùng `kustomize edit set image`) →
  ArgoCD phát hiện Git đổi → tự sync xuống cluster.

**Verify:**
- Push code test → thấy image mới trong Harbor.
- ArgoCD UI hiển thị `Synced` sau khi commit tag mới, `OutOfSync` trước khi commit
  (chứng minh drift detection hoạt động).
- Sửa tay 1 resource trong cluster (`kubectl edit`) → ArgoCD phát hiện drift, tự
  revert (nếu bật `selfHeal`) hoặc báo `OutOfSync` (nếu tắt — tùy chọn học 2 chế độ).

---

## Giai đoạn 5 — Observability + Secrets + Backup

**Mục tiêu:** Prometheus/Grafana/Alertmanager, Loki, Vault, cert-manager, Velero.

**Metrics + Alert:**
- Helm chart `prometheus-community/kube-prometheus-stack` (đóng gói sẵn cả 3:
  Prometheus + Grafana + Alertmanager). Storage dùng Longhorn.
- Grafana qua Kong route, dashboard mặc định của chart đủ dùng ban đầu.
- Alertmanager: cấu hình 1 receiver đơn giản (webhook hoặc email) để test alert bắn
  ra thật, không cần tích hợp Slack/PagerDuty phức tạp ở giai đoạn học tập.

**Log tập trung:**
- Helm chart `grafana/loki-stack` (Loki + Promtail). Promtail DaemonSet tự thu log
  mọi pod, không cần cấu hình thêm. Thêm Loki làm datasource trong Grafana.

**Secrets:**
- Helm chart `hashicorp/vault`, mode dev/standalone (không cần Vault HA cluster cho
  homelab — ghi rõ trong runbook đây là giới hạn phạm vi, production cần Vault HA +
  auto-unseal).
- Migrate secret Phase 2/3 (Postgres password, robot account Harbor) vào Vault, dùng
  Vault Agent Injector hoặc External Secrets Operator để inject vào pod — chọn
  External Secrets Operator (đơn giản hơn, chuẩn hơn để học pattern GitOps-friendly).

**PKI nội bộ:**
- `cert-manager` Helm chart + `ClusterIssuer` tự ký (self-signed CA nội bộ, không
  cần Let's Encrypt vì lab không public). Cấp cert TLS cho Kong route thay vì HTTP
  thuần — nâng toàn bộ route Phase 3/4 lên HTTPS nội bộ.

**Backup cluster:**
- Velero + backend lưu trên `db-1` (dùng MinIO cài trên `db-1` làm S3-compatible
  storage cho Velero, vì Velero cần API S3, không lưu file thô).
- Backup toàn bộ namespace định kỳ (schedule Velero), test restore vào namespace mới
  để xác nhận backup dùng được thật (không chỉ tin backup job "completed").

**Verify:**
- Grafana thấy metric CPU/RAM node và pod.
- Query log 1 pod cụ thể qua Loki trong Grafana.
- Đọc 1 secret qua External Secrets Operator, xác nhận không có plaintext password
  nào còn nằm trong Git.
- Cert do cert-manager cấp valid (browser/`curl` không báo lỗi cert tự ký sau khi
  trust CA nội bộ).
- Velero restore namespace test vào cluster, resource + data (Longhorn PVC) khôi phục
  đúng.

---

## Thứ tự phụ thuộc bắt buộc

Không thể nhảy cóc — mỗi phase cần phase trước chạy sống trên homelab thật:

```
Phase 0 (VM sẵn sàng) → Phase 1 (cluster tồn tại) → Phase 2 (storage sẵn sàng)
    → Phase 3 (app cần storage + cluster) → Phase 4 (registry cần storage,
    ArgoCD cần app manifest từ Phase 3) → Phase 5 (observability cần workload
    thật từ Phase 3/4 để có gì mà quan sát)
```

Code có thể viết trước cho nhiều phase, nhưng **áp dụng lên homelab thật phải theo
đúng thứ tự này** — nếu Phase 3 code trước khi Phase 1/2 chạy thật, rủi ro là giả định
sai về StorageClass/DNS/network sẽ chỉ lộ ra khi apply, sửa lại tốn công hơn viết lại
từ đầu.
