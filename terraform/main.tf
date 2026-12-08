# terraform/main.tf — AWS Foundation adapted for Learner Lab (LabRole + no NAT Gateway)

data "aws_caller_identity" "current" {}

data "aws_iam_role" "lab_role" {
  name = var.lab_role_name
}

data "aws_iam_instance_profile" "lab_profile" {
  name = var.lab_instance_profile_name
}

# --- Amazon ECR Repositories (all 5 microservices) ---
locals {
  microservices = ["ui", "catalog", "cart", "orders", "checkout"]
}

resource "aws_ecr_repository" "services" {
  for_each     = toset(local.microservices)
  name         = "retail-${each.value}"
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

# --- Amazon DynamoDB Tables ---
resource "aws_dynamodb_table" "carts" {
  name         = "shopops-carts"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  attribute {
    name = "customerId"
    type = "S"
  }

  global_secondary_index {
    name            = "idx_global_customerId"
    hash_key        = "customerId"
    projection_type = "ALL"
  }
}

resource "aws_dynamodb_table" "incidents" {
  name         = "shopops-incidents"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}

# --- Amazon EKS Cluster (LabRole) ---
resource "aws_eks_cluster" "shopops" {
  name     = var.cluster_name
  role_arn = data.aws_iam_role.lab_role.arn
  version  = var.eks_version

  vpc_config {
    subnet_ids              = aws_subnet.public[*].id
    endpoint_public_access  = true
    endpoint_private_access = true
  }

  depends_on = [aws_route_table_association.public]
}

# --- Amazon EKS Managed Node Group (2 x t3.medium, LabRole) ---
resource "aws_eks_node_group" "workers" {
  cluster_name    = aws_eks_cluster.shopops.name
  node_group_name = "shopops-workers"
  node_role_arn   = data.aws_iam_role.lab_role.arn
  subnet_ids      = aws_subnet.public[*].id
  instance_types  = var.node_instance_types

  scaling_config {
    desired_size = 2
    max_size     = 3
    min_size     = 1
  }

  update_config {
    max_unavailable = 1
  }

  depends_on = [aws_eks_cluster.shopops]
}

# --- EKS Add-on: EBS CSI Driver for gp3 persistent volumes (Prometheus & Grafana) ---
resource "aws_eks_addon" "ebs_csi" {
  cluster_name                = aws_eks_cluster.shopops.name
  addon_name                  = "aws-ebs-csi-driver"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.workers]
}
