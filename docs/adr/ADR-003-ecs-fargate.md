# ADR-003: Use ECS Fargate for Backend

## Context

The backend should be containerized and production-like without requiring Kubernetes operations.

## Decision

Use ECS Fargate behind an Application Load Balancer.

## Consequences

The project avoids EC2 cluster management. It still teaches containers, task definitions, service deployment, IAM roles, ALB, logs, and autoscaling basics.
