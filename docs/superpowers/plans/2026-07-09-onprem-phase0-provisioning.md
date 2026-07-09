# On-Prem Homelab — Giai đoạn 0: Provisioning & Nền tảng (Implementation Plan)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Xây bộ Ansible từ node `control` để provision 8 VM Ubuntu (user/SSH/sudo, package baseline + NTP, hardening firewall/SSH, DNS nội bộ `*.lab.local`), chạy idempotent và có task tự xác minh.

**Architecture:** Một repo con `onprem/ansible/` chứa inventory tĩnh (8 host chia nhóm theo vai trò), 3 role (`common`, `hardening`, `dns`), một playbook `bootstrap.yml` (chạy lần đầu bằng user cài sẵn) và một playbook tổng `site.yml` (chạy bằng user `devops` đã tạo). "Test" của hạ tầng = syntax-check + ansible-lint (chạy local, không cần VM) + `--check` dry-run + chạy lại kiểm `changed=0` + các task `assert` xác minh trạng thái (chạy trên VM thật, do người dùng thực hiện).

**Tech Stack:** Ansible (core ≥ 2.15), Ubuntu Server, `ufw`, `fail2ban`, `chrony` (NTP), `dnsmasq`, `ansible-lint`, `yamllint`.

**Ranh giới thực thi:** Claude viết code + chạy được các kiểm tra tĩnh local (`ansible-playbook --syntax-check`, `ansible-lint`, `yamllint`, `ansible-inventory --list`). Việc `ansible-playbook` apply lên VM thật do **người dùng** chạy trên homelab rồi báo kết quả.

---

## Điều kiện tiền đề (người dùng làm thủ công trước khi apply)

Không phải task của Claude, nhưng plan giả định các điều sau đã đúng khi tới bước apply:

1. 8 VM Ubuntu đang chạy, có IP tĩnh trong LAN.
2. Trên node `control` đã cài Ansible: `sudo apt update && sudo apt install -y ansible` (hoặc `pipx install ansible-core`).
3. Node `control` có một SSH keypair (`~/.ssh/id_ed25519`) và **user khởi tạo** (ví dụ user Ubuntu mặc định lúc cài VM, gọi là `ubuntu`) SSH được tới cả 7 VM còn lại bằng key đó — đây là user dùng cho `bootstrap.yml`.
4. Người dùng điền IP thật vào `inventory/hosts.ini` (Task 2 tạo file mẫu; người dùng thay IP).

---

## File Structure

Tạo mới dưới `onprem/`:

```
onprem/
  ansible/
    ansible.cfg                          # cấu hình Ansible: inventory path, ssh, roles
    requirements.txt                     # ansible-core, ansible-lint, yamllint (cho control node)
    .ansible-lint                        # cấu hình ansible-lint
    .yamllint                            # cấu hình yamllint
    inventory/
      hosts.ini                          # 8 VM chia nhóm control/k3s_servers/k3s_agents/lb/db
      group_vars/
        all.yml                          # domain lab.local, timezone, NTP servers, devops user
        control.yml                      # biến riêng node control (DNS upstream, dhcp range off)
    roles/
      common/
        tasks/main.yml                   # hostname, /etc/hosts, packages, chrony/NTP
        handlers/main.yml                # restart chrony
        templates/hosts.j2               # /etc/hosts sinh từ inventory
      hardening/
        tasks/main.yml                   # ufw, fail2ban, sshd hardening
        handlers/main.yml                # restart ssh, reload ufw
        templates/jail.local.j2          # fail2ban jail
      dns/
        tasks/main.yml                   # dnsmasq trên control, resolver trên các host khác
        handlers/main.yml                # restart dnsmasq
        templates/dnsmasq-lab.conf.j2    # cấu hình dnsmasq (A records *.lab.local)
    playbooks/
      bootstrap.yml                      # tạo user devops + đẩy key + sudo nopasswd (chạy bằng user init)
      site.yml                           # gọi common, hardening, dns + verify block
  docs/
    onprem-runbook.md                    # lệnh vận hành Giai đoạn 0
  README.md                              # hướng dẫn khởi động onprem
```

---

## Task 1: Scaffold thư mục + ansible.cfg + tooling config

**Files:**
- Create: `onprem/ansible/ansible.cfg`
- Create: `onprem/ansible/requirements.txt`
- Create: `onprem/ansible/.ansible-lint`
- Create: `onprem/ansible/.yamllint`

- [ ] **Step 1: Tạo cây thư mục**

Run:
```bash
mkdir -p "onprem/ansible/inventory/group_vars" \
         "onprem/ansible/roles/common/tasks" \
         "onprem/ansible/roles/common/handlers" \
         "onprem/ansible/roles/common/templates" \
         "onprem/ansible/roles/hardening/tasks" \
         "onprem/ansible/roles/hardening/handlers" \
         "onprem/ansible/roles/hardening/templates" \
         "onprem/ansible/roles/dns/tasks" \
         "onprem/ansible/roles/dns/handlers" \
         "onprem/ansible/roles/dns/templates" \
         "onprem/ansible/playbooks" \
         "onprem/docs"
```

- [ ] **Step 2: Viết `onprem/ansible/ansible.cfg`**

```ini
[defaults]
inventory = inventory/hosts.ini
roles_path = roles
host_key_checking = False
retry_files_enabled = False
stdout_callback = yaml
interpreter_python = auto_silent
timeout = 30

[privilege_escalation]
become = True
become_method = sudo

[ssh_connection]
pipelining = True
ssh_args = -o ControlMaster=auto -o ControlPersist=60s
```

- [ ] **Step 3: Viết `onprem/ansible/requirements.txt`**

```text
ansible-core>=2.15
ansible-lint>=24.0
yamllint>=1.35
```

- [ ] **Step 4: Viết `onprem/ansible/.ansible-lint`**

```yaml
---
profile: production
exclude_paths:
  - .cache/
skip_list:
  - var-naming[no-role-prefix]
```

- [ ] **Step 5: Viết `onprem/ansible/.yamllint`**

```yaml
---
extends: default
rules:
  line-length:
    max: 160
  truthy:
    allowed-values: ["true", "false"]
  comments:
    min-spaces-from-content: 1
```

- [ ] **Step 6: Commit**

```bash
git add onprem/ansible/ansible.cfg onprem/ansible/requirements.txt \
        onprem/ansible/.ansible-lint onprem/ansible/.yamllint
git commit -m "chore(onprem): scaffold ansible config and lint tooling"
```

---

## Task 2: Inventory + group_vars

**Files:**
- Create: `onprem/ansible/inventory/hosts.ini`
- Create: `onprem/ansible/inventory/group_vars/all.yml`
- Create: `onprem/ansible/inventory/group_vars/control.yml`

- [ ] **Step 1: Viết `onprem/ansible/inventory/hosts.ini`**

> Người dùng thay `ansible_host` bằng IP thật. `ansible_user` mặc định `ubuntu` cho lần bootstrap; sau khi có `devops` sẽ override ở group_vars.

```ini
# Điền IP thật vào ansible_host. Hostname bên trái = tên trong /etc/hosts + DNS.
[control]
control ansible_host=192.168.1.10

[k3s_servers]
k3s-server-1 ansible_host=192.168.1.11
k3s-server-2 ansible_host=192.168.1.12

[k3s_agents]
k3s-agent-1 ansible_host=192.168.1.21
k3s-agent-2 ansible_host=192.168.1.22
k3s-agent-3 ansible_host=192.168.1.23

[lb]
lb-1 ansible_host=192.168.1.30

[db]
db-1 ansible_host=192.168.1.40

# Nhóm gộp: tất cả host được provision (không gồm control cho vài task DNS client)
[all_nodes:children]
control
k3s_servers
k3s_agents
lb
db

[all_nodes:vars]
ansible_python_interpreter=/usr/bin/python3
```

- [ ] **Step 2: Viết `onprem/ansible/inventory/group_vars/all.yml`**

```yaml
---
# User vận hành sẽ được bootstrap.yml tạo trên mọi host.
devops_user: devops
# Đường dẫn public key trên control node dùng để đẩy vào devops_user.
devops_pubkey_path: "~/.ssh/id_ed25519.pub"

# Sau khi bootstrap xong, site.yml đăng nhập bằng devops_user.
ansible_user: "{{ devops_user }}"

# Domain nội bộ + hạ tầng chung.
lab_domain: lab.local
lab_timezone: Asia/Ho_Chi_Minh
ntp_servers:
  - 0.pool.ntp.org
  - 1.pool.ntp.org

# Package baseline cài trên mọi host.
common_packages:
  - curl
  - vim
  - htop
  - chrony
  - net-tools
  - dnsutils

# Cổng SSH (giữ mặc định 22 cho học tập).
ssh_port: 22
```

- [ ] **Step 3: Viết `onprem/ansible/inventory/group_vars/control.yml`**

```yaml
---
# IP của control node trong LAN — các host khác trỏ resolver về đây.
# Người dùng đặt bằng IP thật của control (khớp hosts.ini).
dns_server_ip: 192.168.1.10

# Upstream DNS mà dnsmasq forward các query ngoài lab.local.
dns_upstream:
  - 1.1.1.1
  - 8.8.8.8
```

- [ ] **Step 4: Kiểm tra inventory parse được (chạy local, không cần VM)**

Run:
```bash
cd onprem/ansible && ansible-inventory --list >/dev/null && echo INVENTORY_OK
```
Expected: in ra `INVENTORY_OK` (không lỗi YAML/INI).

- [ ] **Step 5: Commit**

```bash
git add onprem/ansible/inventory/
git commit -m "feat(onprem): add ansible inventory and group_vars"
```

---

## Task 3: Playbook `bootstrap.yml` (tạo user devops + SSH key + sudo)

**Files:**
- Create: `onprem/ansible/playbooks/bootstrap.yml`

- [ ] **Step 1: Viết `onprem/ansible/playbooks/bootstrap.yml`**

> Chạy MỘT LẦN bằng user khởi tạo (`ubuntu`). Nó tạo `devops`, đẩy public key, cấp sudo nopasswd. Sau đó `site.yml` đăng nhập bằng `devops`.

```yaml
---
- name: Bootstrap devops user on all nodes
  hosts: all_nodes
  become: true
  # Override ansible_user vì lúc này devops CHƯA tồn tại — dùng user init.
  vars:
    ansible_user: ubuntu
  tasks:
    - name: Create devops group
      ansible.builtin.group:
        name: "{{ devops_user }}"
        state: present

    - name: Create devops user
      ansible.builtin.user:
        name: "{{ devops_user }}"
        group: "{{ devops_user }}"
        shell: /bin/bash
        create_home: true
        state: present

    - name: Install devops authorized key
      ansible.posix.authorized_key:
        user: "{{ devops_user }}"
        state: present
        key: "{{ lookup('file', devops_pubkey_path) }}"

    - name: Grant passwordless sudo to devops
      ansible.builtin.copy:
        dest: "/etc/sudoers.d/90-{{ devops_user }}"
        content: "{{ devops_user }} ALL=(ALL) NOPASSWD:ALL\n"
        owner: root
        group: root
        mode: "0440"
        validate: "visudo -cf %s"
```

- [ ] **Step 2: Cài collection phụ thuộc (chạy local trên control)**

`ansible.posix` chứa module `authorized_key`. Ghi chú trong runbook, và cài:

Run:
```bash
ansible-galaxy collection install ansible.posix
```
Expected: cài thành công (hoặc "already installed").

- [ ] **Step 3: Syntax-check (chạy local, không cần VM)**

Run:
```bash
cd onprem/ansible && ansible-playbook playbooks/bootstrap.yml --syntax-check
```
Expected: `playbook: playbooks/bootstrap.yml` không lỗi.

- [ ] **Step 4: Commit**

```bash
git add onprem/ansible/playbooks/bootstrap.yml
git commit -m "feat(onprem): add bootstrap playbook for devops user"
```

---

## Task 4: Role `common` (hostname, /etc/hosts, packages, NTP)

**Files:**
- Create: `onprem/ansible/roles/common/tasks/main.yml`
- Create: `onprem/ansible/roles/common/handlers/main.yml`
- Create: `onprem/ansible/roles/common/templates/hosts.j2`

- [ ] **Step 1: Viết `onprem/ansible/roles/common/templates/hosts.j2`**

> Sinh `/etc/hosts` từ inventory: mỗi host có dòng `IP  name  name.lab.local`.

```jinja
127.0.0.1 localhost
127.0.1.1 {{ inventory_hostname }}

# --- Lab hosts (managed by Ansible) ---
{% for host in groups['all_nodes'] %}
{{ hostvars[host].ansible_host }} {{ host }} {{ host }}.{{ lab_domain }}
{% endfor %}
```

- [ ] **Step 2: Viết `onprem/ansible/roles/common/handlers/main.yml`**

```yaml
---
- name: Restart chrony
  ansible.builtin.service:
    name: chrony
    state: restarted
```

- [ ] **Step 3: Viết `onprem/ansible/roles/common/tasks/main.yml`**

```yaml
---
- name: Set hostname
  ansible.builtin.hostname:
    name: "{{ inventory_hostname }}"

- name: Set timezone
  community.general.timezone:
    name: "{{ lab_timezone }}"

- name: Install baseline packages
  ansible.builtin.apt:
    name: "{{ common_packages }}"
    state: present
    update_cache: true
    cache_valid_time: 3600

- name: Render /etc/hosts
  ansible.builtin.template:
    src: hosts.j2
    dest: /etc/hosts
    owner: root
    group: root
    mode: "0644"

- name: Configure chrony NTP servers
  ansible.builtin.copy:
    dest: /etc/chrony/conf.d/lab-ntp.conf
    content: |
      {% for server in ntp_servers %}
      server {{ server }} iburst
      {% endfor %}
    owner: root
    group: root
    mode: "0644"
  notify: Restart chrony

- name: Ensure chrony running and enabled
  ansible.builtin.service:
    name: chrony
    state: started
    enabled: true
```

- [ ] **Step 4: Cài `community.general` collection (module timezone)**

Run:
```bash
ansible-galaxy collection install community.general
```
Expected: cài thành công.

- [ ] **Step 5: Commit**

```bash
git add onprem/ansible/roles/common/
git commit -m "feat(onprem): add common role (hostname, hosts, packages, ntp)"
```

---

## Task 5: Role `hardening` (ufw, fail2ban, sshd)

**Files:**
- Create: `onprem/ansible/roles/hardening/tasks/main.yml`
- Create: `onprem/ansible/roles/hardening/handlers/main.yml`
- Create: `onprem/ansible/roles/hardening/templates/jail.local.j2`

- [ ] **Step 1: Viết `onprem/ansible/roles/hardening/templates/jail.local.j2`**

```jinja
[DEFAULT]
bantime = 1h
findtime = 10m
maxretry = 5
backend = systemd

[sshd]
enabled = true
port = {{ ssh_port }}
```

- [ ] **Step 2: Viết `onprem/ansible/roles/hardening/handlers/main.yml`**

```yaml
---
- name: Restart ssh
  ansible.builtin.service:
    name: ssh
    state: restarted

- name: Restart fail2ban
  ansible.builtin.service:
    name: fail2ban
    state: restarted
```

- [ ] **Step 3: Viết `onprem/ansible/roles/hardening/tasks/main.yml`**

> Thứ tự quan trọng: mở SSH trong ufw TRƯỚC khi bật deny inbound, tránh tự khóa mình.

```yaml
---
- name: Install ufw and fail2ban
  ansible.builtin.apt:
    name:
      - ufw
      - fail2ban
    state: present
    update_cache: true
    cache_valid_time: 3600

- name: Allow SSH through ufw (before enabling)
  community.general.ufw:
    rule: allow
    port: "{{ ssh_port }}"
    proto: tcp

- name: Set ufw default deny incoming
  community.general.ufw:
    direction: incoming
    policy: deny

- name: Set ufw default allow outgoing
  community.general.ufw:
    direction: outgoing
    policy: allow

- name: Enable ufw
  community.general.ufw:
    state: enabled

- name: Configure fail2ban jail
  ansible.builtin.template:
    src: jail.local.j2
    dest: /etc/fail2ban/jail.local
    owner: root
    group: root
    mode: "0644"
  notify: Restart fail2ban

- name: Ensure fail2ban running and enabled
  ansible.builtin.service:
    name: fail2ban
    state: started
    enabled: true

- name: Harden sshd (no root login, no password auth)
  ansible.builtin.copy:
    dest: /etc/ssh/sshd_config.d/99-hardening.conf
    content: |
      PermitRootLogin no
      PasswordAuthentication no
      ChallengeResponseAuthentication no
      KbdInteractiveAuthentication no
    owner: root
    group: root
    mode: "0644"
    validate: "sshd -t -f %s"
  notify: Restart ssh
```

- [ ] **Step 4: Commit**

```bash
git add onprem/ansible/roles/hardening/
git commit -m "feat(onprem): add hardening role (ufw, fail2ban, sshd)"
```

---

## Task 6: Role `dns` (dnsmasq trên control + resolver trên client)

**Files:**
- Create: `onprem/ansible/roles/dns/tasks/main.yml`
- Create: `onprem/ansible/roles/dns/handlers/main.yml`
- Create: `onprem/ansible/roles/dns/templates/dnsmasq-lab.conf.j2`

- [ ] **Step 1: Viết `onprem/ansible/roles/dns/templates/dnsmasq-lab.conf.j2`**

> dnsmasq trên control: khai báo A record cho từng host `*.lab.local`, forward phần còn lại lên upstream. Không bật DHCP (VM đã có IP tĩnh).

```jinja
# Managed by Ansible — dnsmasq lab config
domain-needed
bogus-priv
no-resolv
{% for up in dns_upstream %}
server={{ up }}
{% endfor %}

local=/{{ lab_domain }}/
domain={{ lab_domain }}
expand-hosts

{% for host in groups['all_nodes'] %}
address=/{{ host }}.{{ lab_domain }}/{{ hostvars[host].ansible_host }}
{% endfor %}
```

- [ ] **Step 2: Viết `onprem/ansible/roles/dns/handlers/main.yml`**

```yaml
---
- name: Restart dnsmasq
  ansible.builtin.service:
    name: dnsmasq
    state: restarted

- name: Restart systemd-resolved
  ansible.builtin.service:
    name: systemd-resolved
    state: restarted
```

- [ ] **Step 3: Viết `onprem/ansible/roles/dns/tasks/main.yml`**

> Chỉ cài dnsmasq trên control. Trên các host khác, trỏ resolver về control IP qua systemd-resolved drop-in.

```yaml
---
- name: Install dnsmasq (control only)
  ansible.builtin.apt:
    name: dnsmasq
    state: present
    update_cache: true
    cache_valid_time: 3600
  when: inventory_hostname in groups['control']

- name: Deploy dnsmasq lab config (control only)
  ansible.builtin.template:
    src: dnsmasq-lab.conf.j2
    dest: /etc/dnsmasq.d/lab.conf
    owner: root
    group: root
    mode: "0644"
  when: inventory_hostname in groups['control']
  notify: Restart dnsmasq

- name: Ensure dnsmasq running and enabled (control only)
  ansible.builtin.service:
    name: dnsmasq
    state: started
    enabled: true
  when: inventory_hostname in groups['control']

- name: Point resolver at control (non-control hosts)
  ansible.builtin.copy:
    dest: /etc/systemd/resolved.conf.d/lab-dns.conf
    content: |
      [Resolve]
      DNS={{ dns_server_ip }}
      Domains=~{{ lab_domain }}
    owner: root
    group: root
    mode: "0644"
  when: inventory_hostname not in groups['control']
  notify: Restart systemd-resolved
```

> Cả hai handler (`Restart dnsmasq`, `Restart systemd-resolved`) đã được định nghĩa ở Step 2, nên các `notify` ở trên đều khớp.

- [ ] **Step 4: Commit**

```bash
git add onprem/ansible/roles/dns/
git commit -m "feat(onprem): add dns role (dnsmasq on control, resolver on clients)"
```

---

## Task 7: Playbook tổng `site.yml` + verify block

**Files:**
- Create: `onprem/ansible/playbooks/site.yml`

- [ ] **Step 1: Viết `onprem/ansible/playbooks/site.yml`**

> Chạy bằng `devops` (đã bootstrap). Gọi 3 role theo thứ tự, rồi block `assert`/`command` tự xác minh trạng thái.

```yaml
---
- name: Provision all lab nodes
  hosts: all_nodes
  become: true
  roles:
    - common
    - hardening
    - dns

- name: Verify provisioning state
  hosts: all_nodes
  become: true
  gather_facts: false
  tasks:
    - name: Check ufw is active
      ansible.builtin.command: ufw status
      register: ufw_status
      changed_when: false

    - name: Assert ufw active
      ansible.builtin.assert:
        that: "'Status: active' in ufw_status.stdout"
        fail_msg: "ufw is not active on {{ inventory_hostname }}"

    - name: Check sshd rejects root login
      ansible.builtin.command: sshd -T
      register: sshd_cfg
      changed_when: false

    - name: Assert root login disabled
      ansible.builtin.assert:
        that: "'permitrootlogin no' in sshd_cfg.stdout"
        fail_msg: "PermitRootLogin is not 'no' on {{ inventory_hostname }}"

    - name: Assert password auth disabled
      ansible.builtin.assert:
        that: "'passwordauthentication no' in sshd_cfg.stdout"
        fail_msg: "PasswordAuthentication is not 'no' on {{ inventory_hostname }}"

    - name: Check chrony is synchronized
      ansible.builtin.command: chronyc tracking
      register: chrony_tracking
      changed_when: false

    - name: Assert chrony has a reference
      ansible.builtin.assert:
        that: "'Reference ID' in chrony_tracking.stdout"
        fail_msg: "chrony not tracking a source on {{ inventory_hostname }}"

    - name: Verify dnsmasq resolves a lab hostname (control only)
      ansible.builtin.command: "dig +short k3s-server-1.{{ lab_domain }} @127.0.0.1"
      register: dig_result
      changed_when: false
      when: inventory_hostname in groups['control']

    - name: Assert lab DNS resolves (control only)
      ansible.builtin.assert:
        that: "hostvars['k3s-server-1'].ansible_host in dig_result.stdout"
        fail_msg: "dnsmasq did not resolve k3s-server-1.{{ lab_domain }}"
      when: inventory_hostname in groups['control']
```

- [ ] **Step 2: Syntax-check cả hai playbook (local)**

Run:
```bash
cd onprem/ansible && ansible-playbook playbooks/site.yml --syntax-check && \
  ansible-playbook playbooks/bootstrap.yml --syntax-check && echo SYNTAX_OK
```
Expected: in `SYNTAX_OK`.

- [ ] **Step 3: yamllint + ansible-lint (local, không cần VM)**

Run:
```bash
cd onprem/ansible && yamllint . && ansible-lint playbooks/site.yml playbooks/bootstrap.yml
```
Expected: yamllint không lỗi; ansible-lint không có finding mức `error` (cảnh báo `warning` chấp nhận được, ghi lại nếu còn).

- [ ] **Step 4: Commit**

```bash
git add onprem/ansible/playbooks/site.yml
git commit -m "feat(onprem): add site playbook with verification block"
```

---

## Task 8: Runbook + README

**Files:**
- Create: `onprem/docs/onprem-runbook.md`
- Create: `onprem/README.md`

- [ ] **Step 1: Viết `onprem/README.md`**

```markdown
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

Sửa `inventory/hosts.ini` — thay IP thật. Sửa `inventory/group_vars/control.yml`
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
```

- [ ] **Step 2: Viết `onprem/docs/onprem-runbook.md`**

```markdown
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
```

- [ ] **Step 3: Commit**

```bash
git add onprem/README.md onprem/docs/onprem-runbook.md
git commit -m "docs(onprem): add readme and phase-0 runbook"
```

---

## Tiêu chí hoàn thành (Definition of Done)

Kiểm tra tĩnh (Claude chạy được, không cần VM):
- [ ] `ansible-inventory --list` parse sạch.
- [ ] `--syntax-check` xanh cho cả `site.yml` và `bootstrap.yml`.
- [ ] `yamllint .` không lỗi.
- [ ] `ansible-lint` không có finding mức `error`.

Apply trên homelab (người dùng chạy, báo lại):
- [ ] `bootstrap.yml` tạo được user `devops` + key trên cả 8 host.
- [ ] `site.yml` chạy xanh toàn bộ; verify block không fail assert.
- [ ] Chạy lại `site.yml` cho `changed=0` (idempotent).
- [ ] `dig k3s-server-1.lab.local @control` phân giải đúng IP.
- [ ] `ssh root@<host>` bị từ chối; `ufw status` active với rule SSH.

---

## Self-Review Notes

- **Spec coverage:** bootstrap (Task 3) ✓, common/hostname/hosts/packages/NTP (Task 4) ✓,
  hardening ufw/fail2ban/sshd (Task 5) ✓, dnsmasq DNS nội bộ (Task 6) ✓, site.yml + verify
  (Task 7) ✓, runbook + smoke test (Task 8) ✓. YAGNI: không cài docker/runtime — đúng spec.
- **Ranh giới thực thi:** mọi bước "test" của Claude là kiểm tra tĩnh local; apply do người
  dùng — phản ánh đúng ràng buộc trong spec.
- **Type/name consistency:** biến `devops_user`, `lab_domain`, `dns_server_ip`, `dns_upstream`,
  `ntp_servers`, `common_packages`, `ssh_port`, nhóm `all_nodes`/`control` dùng nhất quán giữa
  inventory, group_vars, roles, playbooks.
```
