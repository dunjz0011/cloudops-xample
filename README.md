# CloudOps Learning Infrastructure

AWS learning project that models a practical web platform:

- React frontend on S3 + CloudFront
- Python FastAPI backend on ECS Fargate behind ALB
- PostgreSQL on private RDS
- SSM-first private access
- Secrets Manager, Parameter Store, ACM, WAF, CloudWatch, SNS
- GitHub Actions CI/CD for `dev` and `staging`

Target setup:

- AWS account: one personal account
- Region: `ap-southeast-1`
- DNS: domain bought on Hostinger and currently managed by Cloudflare
- Cost posture: low-cost learning, still realistic

## Quick Start

1. Configure AWS credentials locally:

```bash
aws configure
aws sts get-caller-identity
```

2. Create remote state resources:

```bash
cd infra/bootstrap
terraform init
terraform apply
```

3. Copy backend config examples and update bucket/table names from bootstrap outputs:

```bash
cp infra/environments/dev/backend.hcl.example infra/environments/dev/backend.hcl
cp infra/environments/staging/backend.hcl.example infra/environments/staging/backend.hcl
```

4. Review environment variables:

```bash
cp infra/environments/dev/terraform.tfvars.example infra/environments/dev/terraform.tfvars
cp infra/environments/staging/terraform.tfvars.example infra/environments/staging/terraform.tfvars
```

5. Deploy dev:

```bash
cd infra/environments/dev
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

## Cost Warning

This is not guaranteed free. ALB, NAT Gateway, RDS, WAF, CloudFront, VPC endpoints, and data transfer can cost money. Destroy environments when not learning:

```bash
terraform destroy
```

## Repository Layout

```text
apps/
  backend/          FastAPI service and SQL migrations
  frontend/         React app
infra/
  bootstrap/        S3 + DynamoDB Terraform state backend
  environments/     dev and staging roots
  modules/          reusable Terraform modules
docs/
  adr/              architecture decisions
  troubleshooting.md
scripts/
  e2e-check.sh      post-deploy verification checklist script
```

Read next:

- [Architecture](ARCHITECTURE.md)
- [Deployment](DEPLOY.md)
- [Runbook](RUNBOOK.md)
- [Troubleshooting](docs/troubleshooting.md)
