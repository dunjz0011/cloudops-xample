#!/usr/bin/env bash
set -euo pipefail

ENVIRONMENT="${1:-dev}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT_DIR/infra/environments/$ENVIRONMENT"

if [[ ! -d "$TF_DIR" ]]; then
  echo "Unknown environment: $ENVIRONMENT"
  exit 1
fi

cd "$TF_DIR"

ALB_DNS="$(terraform output -raw alb_dns_name)"
CLOUDFRONT_DNS="$(terraform output -raw cloudfront_domain_name)"

echo "Checking API health through ALB..."
curl -fsS "http://$ALB_DNS/health"
echo

echo "Checking frontend through CloudFront..."
curl -fsSI "https://$CLOUDFRONT_DNS" | head -n 1

echo "E2E smoke checks complete for $ENVIRONMENT."
