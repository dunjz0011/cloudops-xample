# Troubleshooting

## `terraform init` Cannot Find Backend Bucket

Run `infra/bootstrap` first and copy the output bucket/table names into `backend.hcl`.

## ACM Certificate Validation Stuck

If DNS is in Cloudflare, create the ACM validation CNAME records in Cloudflare. For CloudFront certificates, request the certificate in `us-east-1`.

## ECS Task Cannot Pull Image

Check that the ECR repository exists, the image tag exists, and private subnets have egress through NAT Gateway or required VPC endpoints.

## ALB Returns 502

Check target group health. Common causes are wrong container port, failing `/health`, or the security group not allowing ALB to ECS traffic.

## RDS Is Publicly Accessible

The module defaults to private subnets and `publicly_accessible = false`. If AWS shows public access, stop and check subnet group IDs and route tables.

## Cloudflare DNS Does Not Resolve

Create CNAME records:

- `app.example.com` to CloudFront distribution DNS name
- `api.example.com` to ALB DNS name

For ALB records in Cloudflare, use DNS-only mode first while validating.
