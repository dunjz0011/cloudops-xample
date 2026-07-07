# Deploy Guide

## Prerequisites

- AWS account with billing alerts enabled
- AWS CLI configured
- Terraform installed
- Docker installed for backend image builds
- GitHub repository secrets configured for CI/CD

Recommended GitHub secrets:

- `AWS_ROLE_TO_ASSUME`
- `AWS_REGION`
- `TF_STATE_BUCKET`
- `TF_STATE_DYNAMODB_TABLE`

## 1. Bootstrap Remote State

```bash
cd infra/bootstrap
terraform init
terraform apply
```

Record outputs:

- `state_bucket_name`
- `lock_table_name`

## 2. Configure Dev Backend

```bash
cp infra/environments/dev/backend.hcl.example infra/environments/dev/backend.hcl
```

Edit `backend.hcl` with the bootstrap outputs.

## 3. Configure Dev Variables

```bash
cp infra/environments/dev/terraform.tfvars.example infra/environments/dev/terraform.tfvars
```

Set:

- `alert_email`
- `domain_name`
- `hosted_zone_id` only if using Route53
- `certificate_arn` when you have ACM certificates ready

## 4. Deploy Dev

```bash
cd infra/environments/dev
terraform init -backend-config=backend.hcl
terraform fmt -recursive
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

## 5. Build and Deploy Backend

Use GitHub Actions after ECR exists, or build manually:

```bash
aws ecr get-login-password --region ap-southeast-1 | docker login --username AWS --password-stdin <account-id>.dkr.ecr.ap-southeast-1.amazonaws.com
docker build -t cloudops-learning-backend apps/backend
docker tag cloudops-learning-backend:latest <repo-url>:dev
docker push <repo-url>:dev
```

Then update the ECS service through the deploy workflow or:

```bash
aws ecs update-service --cluster <cluster> --service <service> --force-new-deployment
```

## Rollback

Application rollback:

1. Find the previous image tag in ECR.
2. Update the ECS service image tag variable.
3. Run `terraform apply`, or force a new ECS deployment with the previous task definition.

Infrastructure rollback:

1. Revert the Terraform commit.
2. Run `terraform plan`.
3. Apply only after checking the resource replacement summary.

Database rollback:

Use forward-only SQL migrations for normal learning workflows. For destructive schema changes, create a new migration that restores compatibility.
