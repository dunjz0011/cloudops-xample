# ADR-004: Prefer SSM Over SSH Bastion

## Context

Traditional bastion hosts require inbound SSH, key management, and hardening.

## Decision

Use SSM Session Manager as the default private access path. Keep an optional SSM-managed EC2 instance for VPC troubleshooting.

## Consequences

The attack surface is smaller. Operators need IAM permissions instead of SSH keys.
