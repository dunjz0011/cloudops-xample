# Compute Module

Creates ECR, ECS Fargate, ALB, target group, IAM roles, log group, and SSM Parameter Store config for the backend.

The first Terraform apply creates ECR before an image exists. Build and push an image, then apply again or update the ECS service.
