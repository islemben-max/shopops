variable "aws_region" {
  description = "AWS region (AWS Academy Learner Lab uses us-east-1)"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "eks-shopops"
}

variable "eks_version" {
  description = "Kubernetes version for Amazon EKS"
  type        = string
  default     = "1.35"
}

variable "vpc_cidr" {
  description = "CIDR block for the ShopOps VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Two availability zones for EKS public subnets"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (no NAT Gateway to save FinOps cost)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "node_instance_types" {
  description = "EC2 instance types for EKS managed node group"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "jenkins_instance_type" {
  description = "EC2 instance type for Jenkins CI/CD server"
  type        = string
  default     = "t3.small"
}

variable "jenkins_allowed_cidrs" {
  description = "CIDR blocks allowed to reach Jenkins UI (port 8080) and SSH (port 22). Restrict to your IP/32 in production."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "github_webhook_cidrs" {
  description = "CIDR blocks allowed to trigger Jenkins GitHub webhooks on port 8080"
  type        = list(string)
  default     = ["140.82.112.0/20", "185.199.108.0/22", "192.30.252.0/22"]
}

variable "ec2_key_name" {
  description = "Optional EC2 Key Pair name for SSH access to Jenkins (leave null to use EC2 Instance Connect / SSM)"
  type        = string
  default     = null
}

variable "lab_role_name" {
  description = "Pre-existing AWS Academy Learner Lab IAM role"
  type        = string
  default     = "LabRole"
}

variable "lab_instance_profile_name" {
  description = "Pre-existing AWS Academy Learner Lab IAM instance profile"
  type        = string
  default     = "LabInstanceProfile"
}

variable "alert_email" {
  description = "Optional email address to subscribe to the shopops-alerts SNS topic"
  type        = string
  default     = ""
}
