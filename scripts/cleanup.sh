#!/usr/bin/env bash
# Mandatory FinOps protocol before closing each Learner Lab session (4h):
set -euo pipefail

kubectl delete svc --all -n retail || true
helm uninstall monitoring -n monitoring || true
kubectl delete pvc --all -n monitoring || true
cd terraform/ && terraform destroy -auto-approve
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)
if [ -n "${ACCOUNT_ID}" ]; then
  aws s3 rb "s3://shopops-incidents-archive-${ACCOUNT_ID}" --force || true
fi
