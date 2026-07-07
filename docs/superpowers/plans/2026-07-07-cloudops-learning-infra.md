# CloudOps Learning Infrastructure Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a low-cost but realistic AWS CloudOps learning project with Terraform, ECS Fargate, RDS PostgreSQL, S3/CloudFront frontend, CI/CD, observability, and docs.

**Architecture:** One AWS account hosts separate `dev` and `staging` environments using isolated Terraform state keys and environment-specific variables. Reusable modules create network, security, database, compute, frontend, DNS, SSM access, and observability layers.

**Tech Stack:** Terraform, AWS, GitHub Actions, Python FastAPI, Flyway-style SQL migrations, React/Vite, Docker.

---

### Task 1: Repository Foundation

**Files:**
- Create documentation, scripts, app folders, Terraform folders, and workflows.

- [x] Create project directories.
- [x] Add design spec and implementation plan.

### Task 2: Terraform Modules

**Files:**
- Create: `infra/modules/*`

- [x] Add module variables, outputs, implementation, and README files.

### Task 3: Environments and Backend

**Files:**
- Create: `infra/bootstrap/*`
- Create: `infra/environments/dev/*`
- Create: `infra/environments/staging/*`

- [x] Add remote state bootstrap.
- [x] Add dev and staging environment roots.

### Task 4: Applications

**Files:**
- Create: `apps/backend/*`
- Create: `apps/frontend/*`

- [x] Add FastAPI backend, Dockerfile, migrations, and Vite React frontend.

### Task 5: CI/CD and Operations

**Files:**
- Create: `.github/workflows/*`
- Create: `scripts/*`

- [x] Add Terraform CI, deploy, Docker build/deploy, drift detection, and local validation helpers.

### Task 6: Learning Documentation

**Files:**
- Create: `README.md`
- Create: `ARCHITECTURE.md`
- Create: `DEPLOY.md`
- Create: `RUNBOOK.md`
- Create: `docs/troubleshooting.md`
- Create: `docs/adr/*`

- [x] Add full learning docs and ADRs.
