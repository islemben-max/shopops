#!/usr/bin/env bash
# Step 1: Initialization & FinOps (Bash)
set -euo pipefail

REGION="us-east-1"

echo "1) Verifying AWS identity & LabRole..."
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
echo "AWS Account ID: ${ACCOUNT_ID}"
aws iam get-role --role-name LabRole --query "Role.Arn" --output text

STATE_BUCKET="shopops-tf-state-${ACCOUNT_ID}"
LOCK_TABLE="shopops-tf-locks"

echo "2) Creating \$10 AWS FinOps Budget..."
BUDGET_FILE=$(mktemp)
cat > "${BUDGET_FILE}" <<EOF
{
  "BudgetName": "ShopOps-10USD-Budget",
  "BudgetLimit": { "Amount": "10", "Unit": "USD" },
  "TimeUnit": "MONTHLY",
  "BudgetType": "COST"
}
EOF
aws budgets create-budget --account-id "${ACCOUNT_ID}" --budget "file://${BUDGET_FILE}" || \
  echo "Note: Budget already exists or Budgets API is restricted in this Learner Lab."
rm -f "${BUDGET_FILE}"

echo "3) Creating Terraform remote state S3 bucket (${STATE_BUCKET})..."
if ! aws s3api head-bucket --bucket "${STATE_BUCKET}" 2>/dev/null; then
  aws s3api create-bucket --bucket "${STATE_BUCKET}" --region "${REGION}"
  aws s3api put-bucket-versioning --bucket "${STATE_BUCKET}" --versioning-configuration Status=Enabled
  aws s3api put-public-access-block \
    --bucket "${STATE_BUCKET}" \
    --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
fi

echo "4) Creating Terraform DynamoDB lock table (${LOCK_TABLE})..."
if ! aws dynamodb describe-table --table-name "${LOCK_TABLE}" --region "${REGION}" >/dev/null 2>&1; then
  aws dynamodb create-table \
    --table-name "${LOCK_TABLE}" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST \
    --region "${REGION}"
  aws dynamodb wait table-exists --table-name "${LOCK_TABLE}" --region "${REGION}"
fi

cat > terraform/backend.hcl <<EOF
bucket         = "${STATE_BUCKET}"
key            = "shopops/terraform.tfstate"
region         = "${REGION}"
dynamodb_table = "${LOCK_TABLE}"
encrypt        = true
EOF

echo "Generated terraform/backend.hcl."
echo "Uncomment 'backend \"s3\" {}' in terraform/providers.tf and run: cd terraform && terraform init -backend-config=backend.hcl"
