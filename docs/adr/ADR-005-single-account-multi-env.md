# ADR-005: Single Account Multi-Environment

## Context

The user is preparing one personal AWS account. Full multi-account separation is ideal but not available yet.

## Decision

Model `dev` and `staging` as separate Terraform root modules with separate state keys, names, tags, and variables in one AWS account.

## Consequences

This is less isolated than multi-account production, but it is practical for learning and keeps cost lower.
