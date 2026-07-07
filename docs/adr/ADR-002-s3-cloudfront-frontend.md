# ADR-002: Use S3 and CloudFront for Frontend

## Context

Vercel and Amplify are simpler for frontend deployment, but they hide infrastructure details that are valuable for CloudOps learning.

## Decision

Use S3 for static hosting artifacts and CloudFront as the public CDN.

## Consequences

Deployments require bucket sync and CloudFront invalidation, but the project teaches common AWS primitives directly.
