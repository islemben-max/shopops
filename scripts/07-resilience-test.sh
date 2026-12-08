#!/usr/bin/env bash
# Step 7: HPA Resilience, Load Test & Rolling Update/Rollback Verification
set -euo pipefail

echo "1) Ensuring metrics-server, CPU requests on 'ui', and HPA (2 to 5 replicas)..."
if ! kubectl get apiservice v1beta1.metrics.k8s.io >/dev/null 2>&1; then
  helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/ || true
  helm repo update
  helm upgrade --install metrics-server metrics-server/metrics-server -n kube-system --wait --timeout 3m
fi
kubectl set resources deployment/ui -n retail --requests=cpu=100m,memory=256Mi --limits=cpu=300m,memory=512Mi
kubectl apply -f k8s/ui-hpa.yaml
kubectl get hpa -n retail

echo "2) Running short load generator against 'ui' service (60s)..."
kubectl run shopops-loadgen --rm -i --restart=Never -n retail --image=busybox:1.36 -- \
  /bin/sh -c "end=\$(( \$(date +%s) + 60 )); while [ \$(date +%s) -lt \$end ]; do wget -q -O- http://ui.retail.svc.cluster.local >/dev/null 2>&1 || true; done"

echo "3) Checking HPA status after load:"
kubectl get hpa ui-hpa -n retail
kubectl get pods -n retail -l app.kubernetes.io/name=ui

echo "4) Testing rolling update & rollback on 'ui'..."
kubectl set env deployment/ui -n retail SHOPOPS_RELEASE_TEST="v2"
kubectl rollout status deployment/ui -n retail --timeout=180s
kubectl rollout history deployment/ui -n retail

kubectl rollout undo deployment/ui -n retail
kubectl rollout status deployment/ui -n retail --timeout=180s
echo "Rolling update + rollback verified."
