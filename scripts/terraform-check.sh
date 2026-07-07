#!/usr/bin/env bash
set -euo pipefail

terraform fmt -recursive -check infra

for env in dev staging; do
  (
    cd "infra/environments/$env"
    terraform init -backend=false
    terraform validate
  )
done
