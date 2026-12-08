output "aws_account_id" {
  description = "AWS Account ID"
  value       = data.aws_caller_identity.current.account_id
}

output "vpc_id" {
  description = "ShopOps VPC ID"
  value       = aws_vpc.shopops.id
}

output "eks_cluster_name" {
  description = "Amazon EKS Cluster Name"
  value       = aws_eks_cluster.shopops.name
}

output "eks_kubeconfig_command" {
  description = "Command to configure kubectl for the ShopOps EKS cluster"
  value       = "aws eks update-kubeconfig --name ${aws_eks_cluster.shopops.name} --region ${var.aws_region}"
}

output "ecr_repositories" {
  description = "ECR repository URLs for ShopOps microservices"
  value       = { for k, repo in aws_ecr_repository.services : k => repo.repository_url }
}

output "dynamodb_carts_table" {
  description = "DynamoDB table name for shopping carts"
  value       = aws_dynamodb_table.carts.name
}

output "dynamodb_incidents_table" {
  description = "DynamoDB table name for CloudWatch/Lambda incidents"
  value       = aws_dynamodb_table.incidents.name
}

output "incidents_archive_bucket" {
  description = "S3 bucket name for incident JSON archives"
  value       = local.incidents_archive_bucket
}

output "sns_alerts_topic_arn" {
  description = "SNS Topic ARN for CloudWatch alerts"
  value       = aws_sns_topic.alerts.arn
}

output "jenkins_public_ip" {
  description = "Public IP of Jenkins EC2 instance"
  value       = aws_instance.jenkins.public_ip
}

output "jenkins_url" {
  description = "Jenkins Web UI URL"
  value       = "http://${aws_instance.jenkins.public_ip}:8080"
}
