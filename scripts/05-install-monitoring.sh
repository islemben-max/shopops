#!/usr/bin/env bash
# Step 5: Prometheus & Grafana Monitoring (kube-prometheus-stack + gp3)
set -euo pipefail

echo "1) Adding prometheus-community Helm repo..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

echo "2) Installing kube-prometheus-stack in 'monitoring' namespace..."
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  -f monitoring/values-kube-prometheus.yaml \
  --wait --timeout 10m

echo "3) Applying CrashLoopBackOff PrometheusRule..."
kubectl apply -f monitoring/prometheus-rule-crashloop.yaml

echo "4) Verifying PVCs and Pods in 'monitoring'..."
kubectl get pvc -n monitoring
kubectl get pods -n monitoring

echo ""
echo "Access Grafana UI locally via:"
echo "  kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80"
echo "Login: admin / ShopOpsAdmin!ChangeMe"
echo "Access Prometheus UI locally via:"
echo "  kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090"
