#!/usr/bin/env bash
# Step 3: Retail Store & DynamoDB Deployment on Amazon EKS
set -euo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-eks-shopops}"
AWS_REGION="${AWS_REGION:-us-east-1}"

echo "1) Updating kubeconfig for ${CLUSTER_NAME}..."
aws eks update-kubeconfig --name "${CLUSTER_NAME}" --region "${AWS_REGION}"

echo "2) Ensuring worker nodes allow IMDSv2 hop limit = 2 for pod LabRole access..."
for INSTANCE_ID in $(aws ec2 describe-instances \
  --filters "Name=tag:eks:cluster-name,Values=${CLUSTER_NAME}" "Name=instance-state-name,Values=running" \
  --query "Reservations[].Instances[].InstanceId" --output text --region "${AWS_REGION}"); do
  aws ec2 modify-instance-metadata-options --instance-id "${INSTANCE_ID}" --http-put-response-hop-limit 2 --region "${AWS_REGION}" >/dev/null
done

echo "3) Applying gp3 StorageClass..."
kubectl apply -f k8s/storageclass-gp3.yaml

echo "4) Deploying AWS Retail Store microservices with DynamoDB carts & LoadBalancer UI..."
kubectl create namespace retail --dry-run=client -o yaml | kubectl apply -f -
helm dependency build src/app/chart
helm upgrade --install retail src/app/chart -n retail -f k8s/values-retail-shopops.yaml
kubectl set env deployment/carts -n retail AWS_REGION="${AWS_REGION}"

echo "5) Waiting for deployments to become ready..."
kubectl rollout status deployment/ui -n retail --timeout=300s
kubectl rollout status deployment/carts -n retail --timeout=300s

echo "6) Current retail pods and LoadBalancer URL:"
kubectl get pods -n retail
kubectl get svc ui -n retail
