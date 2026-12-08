# CloudWatch Alarm -> SNS Topic -> Python Lambda (LabRole) -> DynamoDB + S3 Archive

locals {
  # Bucket created via `aws s3api` (AWS Academy SCP denies s3:GetBucketObjectLockConfiguration required by aws_s3_bucket resource)
  incidents_archive_bucket = "shopops-incidents-archive-${data.aws_caller_identity.current.account_id}"
}

resource "aws_sns_topic" "alerts" {
  name = "shopops-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.alert_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

data "archive_file" "incident_remediator" {
  type        = "zip"
  source_file = "${path.module}/../lambda/incident_remediator.py"
  output_path = "${path.module}/.build/incident_remediator.zip"
}

resource "aws_lambda_function" "incident_remediator" {
  function_name    = "shopops-incident-remediator"
  role             = data.aws_iam_role.lab_role.arn
  handler          = "incident_remediator.lambda_handler"
  runtime          = "python3.12"
  filename         = data.archive_file.incident_remediator.output_path
  source_code_hash = data.archive_file.incident_remediator.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      INCIDENTS_TABLE  = aws_dynamodb_table.incidents.name
      ARCHIVE_BUCKET   = local.incidents_archive_bucket
      EKS_CLUSTER_NAME = aws_eks_cluster.shopops.name
    }
  }
}

resource "aws_lambda_permission" "allow_sns" {
  statement_id  = "AllowExecutionFromSNS"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.incident_remediator.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alerts.arn
}

resource "aws_sns_topic_subscription" "lambda" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.incident_remediator.arn
}

# CloudWatch Alarm on EKS Node AutoScaling Group CPUUtilization > 75%
resource "aws_cloudwatch_metric_alarm" "eks_node_high_cpu" {
  alarm_name          = "shopops-eks-node-high-cpu"
  alarm_description   = "Triggers when average CPU utilization across ShopOps EKS worker nodes exceeds 75%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Average"
  threshold           = 75
  treat_missing_data  = "notBreaching"

  dimensions = {
    AutoScalingGroupName = aws_eks_node_group.workers.resources[0].autoscaling_groups[0].name
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}
