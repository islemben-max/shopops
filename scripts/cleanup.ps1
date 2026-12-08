# Mandatory FinOps protocol before closing each Learner Lab session (4h)
$ErrorActionPreference = "Continue"

kubectl delete svc --all -n retail
helm uninstall monitoring -n monitoring
kubectl delete pvc --all -n monitoring

Push-Location terraform
terraform destroy -auto-approve
Pop-Location

$AccountId = aws sts get-caller-identity --query Account --output text
if ($AccountId) {
  aws s3 rb "s3://shopops-incidents-archive-$AccountId" --force 2>$null
}

Write-Host "`n--- CLI Verification (remaining resources check) ---" -ForegroundColor Cyan
aws eks list-clusters --region us-east-1
aws ec2 describe-instances --region us-east-1 --filters "Name=instance-state-name,Values=running,pending" --query "Reservations[].Instances[].InstanceId"
aws elb describe-load-balancers --region us-east-1 --query "LoadBalancerDescriptions[].LoadBalancerName"
aws elbv2 describe-load-balancers --region us-east-1 --query "LoadBalancers[].LoadBalancerName"
