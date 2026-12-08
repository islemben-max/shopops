# Jenkins CI/CD EC2 Instance (t3.small + LabInstanceProfile, no static AWS keys)

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "jenkins" {
  name        = "shopops-jenkins-sg"
  description = "Restricted access for ShopOps Jenkins CI/CD server"
  vpc_id      = aws_vpc.shopops.id

  ingress {
    description = "SSH access from allowed CIDRs"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.jenkins_allowed_cidrs
  }

  ingress {
    description = "Jenkins Web UI and GitHub Webhooks"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = distinct(concat(var.jenkins_allowed_cidrs, var.github_webhook_cidrs))
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "shopops-jenkins-sg"
  }
}

resource "aws_instance" "jenkins" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.jenkins_instance_type
  subnet_id                   = aws_subnet.public[0].id
  vpc_security_group_ids      = [aws_security_group.jenkins.id]
  iam_instance_profile        = data.aws_iam_instance_profile.lab_profile.name
  key_name                    = var.ec2_key_name
  associate_public_ip_address = true

  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted   = true
  }

  user_data = <<-EOF
    #!/bin/bash
    set -euxo pipefail

    dnf update -y
    dnf install -y git docker java-21-amazon-corretto-headless unzip jq

    # Enable and start Docker
    systemctl enable --now docker
    usermod -aG docker ec2-user

    # Install Jenkins (LTS)
    curl -fsSL -o /etc/yum.repos.d/jenkins.repo https://pkg.jenkins.io/redhat-stable/jenkins.repo
    rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2023.key
    dnf install -y jenkins
    usermod -aG docker jenkins
    systemctl enable --now jenkins

    # Install kubectl v1.35
    curl -fsSL -o /usr/local/bin/kubectl https://dl.k8s.io/release/v1.35.0/bin/linux/amd64/kubectl
    chmod +x /usr/local/bin/kubectl

    # Install Trivy
    rpm -ivh https://github.com/aquasecurity/trivy/releases/latest/download/trivy_0.58.1_Linux-64bit.rpm || {
      curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin
    }

    # Ensure AWS CLI v2 is available
    if ! command -v aws >/dev/null 2>&1; then
      curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "/tmp/awscliv2.zip"
      unzip -q /tmp/awscliv2.zip -d /tmp
      /tmp/aws/install
      rm -rf /tmp/aws /tmp/awscliv2.zip
    fi
  EOF

  tags = {
    Name = "shopops-jenkins"
  }
}
