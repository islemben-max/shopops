#!/usr/bin/env pwsh
# Step 1: Initialization & FinOps (Windows PowerShell)
$ErrorActionPreference = "Stop"

$Region = "us-east-1"

Write-Host "1) Verifying AWS identity & LabRole..." -ForegroundColor Cyan
$AccountId = aws sts get-caller-identity --query Account --output text
Write-Host "AWS Account ID: $AccountId"
aws iam get-role --role-name LabRole --query "Role.Arn" --output text

$StateBucket = "shopops-tf-state-$AccountId"
$ArchiveBucket = "shopops-incidents-archive-$AccountId"
$LockTable = "shopops-tf-locks"

Write-Host "2) Creating $10 AWS FinOps Budget..." -ForegroundColor Cyan
$BudgetJson = @"
{
  "BudgetName": "ShopOps-10USD-Budget",
  "BudgetLimit": { "Amount": "10", "Unit": "USD" },
  "TimeUnit": "MONTHLY",
  "BudgetType": "COST"
}
"@
$BudgetFile = [System.IO.Path]::GetTempFileName()
Set-Content -Path $BudgetFile -Value $BudgetJson -Encoding Ascii
try {
  aws budgets create-budget --account-id $AccountId --budget "file://$BudgetFile" 2>$null
  Write-Host "Budget created (or already exists)."
} catch {
  Write-Warning "Budget creation skipped/unsupported in Learner Lab IAM or already exists: $_"
} finally {
  Remove-Item $BudgetFile -ErrorAction SilentlyContinue
}

Write-Host "3) Creating Terraform remote state and incidents archive S3 buckets..." -ForegroundColor Cyan
foreach ($BucketName in @($StateBucket, $ArchiveBucket)) {
  aws s3api head-bucket --bucket $BucketName 2>$null
  if ($LASTEXITCODE -ne 0) {
    aws s3api create-bucket --bucket $BucketName --region $Region
    aws s3api put-bucket-versioning --bucket $BucketName --versioning-configuration Status=Enabled
    aws s3api put-public-access-block --bucket $BucketName --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
  }
}

Write-Host "4) Creating Terraform DynamoDB lock table ($LockTable)..." -ForegroundColor Cyan
aws dynamodb describe-table --table-name $LockTable --region $Region 2>$null
if ($LASTEXITCODE -ne 0) {
  aws dynamodb create-table `
    --table-name $LockTable `
    --attribute-definitions AttributeName=LockID,AttributeType=S `
    --key-schema AttributeName=LockID,KeyType=HASH `
    --billing-mode PAY_PER_REQUEST `
    --region $Region
  aws dynamodb wait table-exists --table-name $LockTable --region $Region
}

$BackendHcl = @"
bucket         = "$StateBucket"
key            = "shopops/terraform.tfstate"
region         = "$Region"
dynamodb_table = "$LockTable"
encrypt        = true
"@
Set-Content -Path "terraform/backend.hcl" -Value $BackendHcl -Encoding Ascii
Write-Host "Generated terraform/backend.hcl. Uncomment 'backend \"s3\" {}' in terraform/providers.tf and run: terraform init -backend-config=backend.hcl" -ForegroundColor Green
