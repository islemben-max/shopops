# ShopOps — Automated Deployment of an E-Commerce Platform on Amazon EKS (Learner Lab)

University of Constantine 2 • NTIC Faculty • DevOps & AWS Cloud Module

## Architecture Overview
- **CI/CD Pipeline:** GitHub Webhook → Jenkins (`t3.small` + `LabInstanceProfile`) → Docker → Trivy → Amazon ECR → `kubectl` deploy to EKS
- **Network & Compute:** Public-only VPC `10.0.0.0/16` (2 AZs, no NAT Gateway to save \$35/mo) + Amazon EKS v1.30 (`eks-shopops`, 2× `t3.medium`, `LabRole`) + `aws-ebs-csi-driver`
- **Microservices & Data:** `retail` namespace (`ui`, `catalog`, `carts`, `orders`, `checkout`) + LoadBalancer on `ui` + DynamoDB `shopops-carts`
- **Observability & Serverless:** `monitoring` namespace (`kube-prometheus-stack` with `gp3` EBS PVCs + `ShopOpsPodCrashLooping` rule) + CloudWatch CPU > 75% Alarm → SNS → Python Lambda (`LabRole`) → DynamoDB `shopops-incidents` + S3 JSON archive

---

## Prerequisites (Windows / Local Machine)

1. **Install required CLI tools** (PowerShell):
   ```powershell
   winget install Amazon.AWSCLI Hashicorp.Terraform Helm.Helm GitHub.cli
   ```
   *(Restart your terminal after installing so `aws`, `terraform`, `helm`, and `gh` are in `PATH`.)*

2. **Fork & clone the reference repository:**
   - Fork `https://github.com/aws-containers/retail-store-sample-app` on GitHub under the name **`shopops`**.
   - Clone your fork and copy these ShopOps files (`terraform/`, `lambda/`, `k8s/`, `monitoring/`, `scripts/`, `docs/`, `Jenkinsfile`, `README.md`) into the root of `shopops`.

3. **Configure AWS Academy Learner Lab credentials:**
   - Start the Learner Lab session, click **AWS Details → AWS CLI → Show**, and paste the `[default]` credentials into `~/.aws/credentials` (or export `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` and `AWS_DEFAULT_REGION=us-east-1`).

---

## 7-Step Execution Runbook

### Step 1: Initialization & FinOps
```powershell
./scripts/01-init-finops.ps1
```
Then uncomment `backend "s3" {}` in `terraform/providers.tf` and initialize Terraform remote state:
```powershellPS C:\Users\DELL\OneDrive\Bureau\DO> aws --version
>> terraform version
>> helm version
>> gh --version
aws : The term 'aws' is not recognized as the name of a cmdlet, function, script file, or operable program. Check the 
spelling of the name, or if a path was included, verify that the path is correct and try again.
At line:1 char:1
+ aws --version
+ ~~~
    + CategoryInfo          : ObjectNotFound: (aws:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException

terraform : The term 'terraform' is not recognized as the name of a cmdlet, function, script file, or operable 
program. Check the spelling of the name, or if a path was included, verify that the path is correct and try again.     
At line:2 char:1
+ terraform version
+ ~~~~~~~~~
    + CategoryInfo          : ObjectNotFound: (terraform:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException

helm : The term 'helm' is not recognized as the name of a cmdlet, function, script file, or operable program. Check 
the spelling of the name, or if a path was included, verify that the path is correct and try again.
At line:3 char:1
+ helm version
+ ~~~~
    + CategoryInfo          : ObjectNotFound: (helm:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException

gh : The term 'gh' is not recognized as the name of a cmdlet, function, script file, or operable program. Check the 
spelling of the name, or if a path was included, verify that the path is correct and try again.
At line:4 char:1
+ gh --version
+ ~~
    + CategoryInfo          : ObjectNotFound: (gh:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException

PS C:\Users\DELL\OneDrive\Bureau\DO> 
cd terraform
terraform init -backend-config=backend.hcl
```

### Step 2: Terraform Foundation (VPC, EKS, ECR, Jenkins, Observability)
```powershell
cd terraform
terraform plan
terraform apply -auto-approve
```
Configure `kubectl`:
```powershell
aws eks update-kubeconfig --name eks-shopops --region us-east-1
kubectl get nodes
```

### Step 3: Retail Store & DynamoDB Deployment
```bash
./scripts/03-deploy-app.sh
```
Test the storefront URL from `kubectl get svc ui -n retail` (`EXTERNAL-IP`).

### Step 4: Jenkins CI/CD Pipeline
1. Open `http://<jenkins_public_ip>:8080` (from `terraform output jenkins_url`).
2. Retrieve initial password on Jenkins EC2: `sudo cat /var/lib/jenkins/secrets/initialAdminPassword`.
3. Install suggested plugins, create a **Pipeline** job pointing to your `shopops` GitHub repo (`Jenkinsfile`), and configure the GitHub Webhook (`http://<jenkins_public_ip>:8080/github-webhook/`).

### Step 5: Prometheus & Grafana Monitoring
```bash
./scripts/05-install-monitoring.sh
```
Port-forward Grafana (`kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80`), import Kubernetes cluster dashboards (e.g. ID `315` or `15661`), export JSON, and trigger a `CrashLoopBackOff` test pod in `retail` to verify `ShopOpsPodCrashLooping`.

### Step 6: CloudWatch & Serverless Remediation
Test the SNS → Lambda → DynamoDB (`shopops-incidents`) + S3 archive pipeline:
```bash
SNS_ARN=$(cd terraform && terraform output -raw sns_alerts_topic_arn)
aws sns publish --topic-arn "$SNS_ARN" --subject "ShopOps Test Alarm" --message '{"AlarmName":"shopops-eks-node-high-cpu","NewStateValue":"ALARM","NewStateReason":"Threshold Crossed (>75%)"}'
aws dynamodb scan --table-name shopops-incidents --region us-east-1
```

### Step 7: HPA Resilience & FinOps Cleanup
```bash
./scripts/07-resilience-test.sh
```
Complete your 1-page post-mortem from `docs/post-mortem-template.md`, then **always run cleanup before the 4h Learner Lab session ends**:
```bash
./scripts/cleanup.sh
```
