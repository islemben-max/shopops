# Blameless Post-Mortem — ShopOps Incident Report

- **Date / Time (UTC):** YYYY-MM-DD HH:MM UTC
- **Authors:** `<Student Name(s)>`
- **Severity:** SEV-2 (Simulated Production / Learner Lab Load & CrashLoopBackOff Drill)
- **Status:** Resolved

## 1. Executive Summary
Briefly summarize what happened (e.g., high CPU spike on EKS worker nodes > 75% and/or `CrashLoopBackOff` in namespace `retail`), user impact, and how automated alerting & remediation responded.

## 2. Timeline (UTC)
| Time | Event |
| :--- | :--- |
| HH:MM | Load / fault injection started |
| HH:MM | Prometheus `ShopOpsPodCrashLooping` / CloudWatch `shopops-eks-node-high-cpu` triggered |
| HH:MM | SNS `shopops-alerts` invoked Lambda `shopops-incident-remediator` |
| HH:MM | Incident logged to DynamoDB `shopops-incidents` and archived to S3 |
| HH:MM | HPA scaled `ui` pods / `kubectl rollout undo` restored healthy state |

## 3. Root Cause & Detection
- **Root Cause:** Describe the trigger (traffic surge, misconfigured container image/command, or resource limits).
- **Detection Comparison (Prometheus vs CloudWatch):**
  - *Prometheus + Grafana:* Fast pod/container-level visibility (`CrashLoopBackOff`, pod CPU/memory, HPA scaling).
  - *CloudWatch + SNS + Lambda:* Node/EC2-level AWS-native alerting (`AWS/EC2 CPUUtilization`) with automated serverless persistence into DynamoDB & S3.

## 4. Resolution & Recovery
- Automated HPA scaling (`ui-hpa`, 2 → 5 replicas) / `kubectl rollout undo deployment/ui -n retail`.
- Verified zero lost cart state thanks to managed DynamoDB (`shopops-carts`).

## 5. Action Items (Preventive)
- [ ] Enforce Trivy `CRITICAL` gate in `Jenkinsfile` before production rollout.
- [ ] Tune readiness/liveness probes and HPA CPU target thresholds.
- [ ] Run `scripts/cleanup.sh` at the end of every 4-hour Learner Lab session.
