# ADR-001: Use Terraform Modules

## Context

The project must be useful as a reference months later. A single large Terraform file would hide boundaries and make learning harder.

## Decision

Use Terraform modules for `network`, `security`, `database`, `compute`, `frontend`, `dns`, `bastion`, and `observability`.

## Consequences

The project has more files, but each layer is easier to understand, test, and reuse.
