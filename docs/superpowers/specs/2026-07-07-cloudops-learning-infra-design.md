# CloudOps Learning Infrastructure Design

## Context

This project is for learning CloudOps on one AWS Free Tier-style personal account in `ap-southeast-1`. It should model a realistic web platform without turning into an expensive production clone.

## Decisions

- Use Terraform as the only IaC tool.
- Use separate Terraform state keys for `dev` and `staging` in the same S3 backend.
- Use Python FastAPI for the sample backend.
- Use S3 + CloudFront for the frontend because it teaches common AWS primitives better than Vercel or Amplify.
- Use ECS Fargate behind an ALB for the backend.
- Use private RDS PostgreSQL and Secrets Manager.
- Prefer SSM Session Manager over SSH bastion access. The `bastion` module is an SSM access module with an optional EC2 instance for database troubleshooting.
- Use Cloudflare-hosted DNS as the default path, with Route53 supported when a hosted zone exists.
- Keep `dev` and `staging` in one account with separate names, variables, and state files.

## Cost Posture

The default architecture is realistic and not completely free. ALB, NAT Gateway, RDS, WAF, CloudFront, and VPC endpoints can create charges. Defaults keep instance sizes small and use one NAT Gateway. The docs include notes about destroying environments when not in use.

## Environments

- `dev`: automatic apply after merge to `main`.
- `staging`: manual GitHub Environment approval.

## Data Flow

Users reach the React frontend through CloudFront. The frontend calls the ALB. The ALB routes to ECS Fargate tasks in private subnets. Tasks read database credentials from Secrets Manager and connect to RDS PostgreSQL in isolated database subnets.

## Operations

CloudWatch dashboards and alarms cover ECS CPU/memory, ALB 5xx/latency, and RDS connections. SNS sends email notifications. GitHub Actions runs scheduled drift detection with `terraform plan`.
