# Architecture

## Diagram

```mermaid
flowchart LR
  U[User] --> CF[CloudFront]
  CF --> S3[S3 frontend bucket]
  U --> ALB[Application Load Balancer + WAF]
  ALB --> ECS[ECS Fargate FastAPI tasks]
  ECS --> SM[Secrets Manager]
  ECS --> SSM[Parameter Store]
  ECS --> RDS[(RDS PostgreSQL private)]
  OPS[Operator] --> SSMSESSION[SSM Session Manager]
  SSMSESSION --> OPTBASTION[Optional SSM bastion EC2]
  CW[CloudWatch] --> SNS[SNS email alarms]
  ECS --> CW
  ALB --> CW
  RDS --> CW
```

## Network

Each environment creates a VPC across two Availability Zones. Public subnets host the ALB and NAT Gateway. Private app subnets host ECS tasks. Private database subnets host RDS and have no public route.

For learning cost, the default uses one NAT Gateway. Production usually uses one NAT Gateway per AZ for higher availability.

## Frontend

The frontend uses S3 + CloudFront instead of Vercel or Amplify. This is slightly more setup, but it teaches CDN, object storage, certificates, caching, and invalidations. Cloudflare can keep managing DNS by creating CNAME records that point to the CloudFront distribution.

## Backend

The backend is a Python FastAPI container running on ECS Fargate. ALB health checks call `/health`. ECS reads DB credentials from Secrets Manager and normal config from SSM Parameter Store.

## Database

RDS PostgreSQL lives in private database subnets. It is not publicly reachable. The ECS security group is the only application principal allowed to reach port `5432`.

## Private Access

SSM Session Manager is preferred over a traditional SSH bastion. It avoids inbound SSH, public keys, and open admin ports. An optional SSM-managed EC2 instance can be enabled when you need a shell inside the VPC for debugging.

## DNS

Because the domain is currently managed by Cloudflare, Terraform exposes ALB and CloudFront DNS names. You can manually create Cloudflare CNAME records first. If you later move DNS to Route53, the `dns` module can manage records directly.

## CI/CD

Pull requests run Terraform checks and security scans. Merging to `main` applies `dev`. Deploying `staging` uses GitHub Environments required reviewers. Docker images are pushed to ECR and ECS services are updated after a new image is built.

## Observability

CloudWatch dashboard widgets cover ECS CPU/memory, ALB latency/5xx, and RDS connections. SNS email alarms notify you when thresholds are crossed.
