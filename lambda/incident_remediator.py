"""AWS Lambda handler for ShopOps serverless incident remediation and archiving.

Triggered by Amazon SNS when a CloudWatch Alarm fires on EKS worker node CPU > 75%.
Records each incident in DynamoDB (`shopops-incidents`) and archives a full JSON report in S3.
"""

from __future__ import annotations

import json
import os
import uuid
from datetime import datetime, timezone
from typing import Any

import boto3

dynamodb = boto3.resource("dynamodb")
s3 = boto3.client("s3")

INCIDENTS_TABLE = os.environ.get("INCIDENTS_TABLE", "shopops-incidents")
ARCHIVE_BUCKET = os.environ["ARCHIVE_BUCKET"]
EKS_CLUSTER_NAME = os.environ.get("EKS_CLUSTER_NAME", "eks-shopops")


def _extract_alarm_details(record: dict[str, Any]) -> dict[str, Any]:
    """Parse an SNS record into a normalized incident payload."""
    sns_payload = record.get("Sns", {})
    raw_message = sns_payload.get("Message", "{}")
    try:
        parsed_message = json.loads(raw_message) if isinstance(raw_message, str) else raw_message
    except json.JSONDecodeError:
        parsed_message = {"raw_message": raw_message}

    return {
        "alarm_name": parsed_message.get("AlarmName", sns_payload.get("Subject", "manual-test-alarm")),
        "new_state": parsed_message.get("NewStateValue", "ALARM"),
        "old_state": parsed_message.get("OldStateValue", "OK"),
        "reason": parsed_message.get("NewStateReason", "Triggered via SNS"),
        "state_change_time": parsed_message.get(
            "StateChangeTime", datetime.now(timezone.utc).isoformat()
        ),
        "region": parsed_message.get("Region", os.environ.get("AWS_REGION", "us-east-1")),
        "trigger": parsed_message.get("Trigger", {}),
    }


def lambda_handler(event: dict[str, Any], context: Any) -> dict[str, Any]:
    """Handle SNS CloudWatch alarm events, log to DynamoDB, and archive JSON to S3."""
    table = dynamodb.Table(INCIDENTS_TABLE)
    records = event.get("Records") or [{"Sns": {"Message": json.dumps(event), "Subject": "DirectInvoke"}}]
    processed_ids: list[str] = []

    now = datetime.now(timezone.utc)
    date_prefix = now.strftime("%Y/%m/%d")

    for record in records:
        incident_id = f"inc-{now.strftime('%Y%m%dT%H%M%SZ')}-{uuid.uuid4().hex[:8]}"
        details = _extract_alarm_details(record)

        incident_item = {
            "id": incident_id,
            "cluster_name": EKS_CLUSTER_NAME,
            "alarm_name": details["alarm_name"],
            "new_state": details["new_state"],
            "old_state": details["old_state"],
            "reason": details["reason"],
            "state_change_time": details["state_change_time"],
            "recorded_at": now.isoformat(),
            "remediation_status": "LOGGED_AND_ARCHIVED",
        }

        table.put_item(Item=incident_item)

        archive_key = f"incidents/{date_prefix}/{incident_id}.json"
        archive_body = {
            "incident": incident_item,
            "trigger": details["trigger"],
            "aws_request_id": getattr(context, "aws_request_id", "local-test"),
        }

        s3.put_object(
            Bucket=ARCHIVE_BUCKET,
            Key=archive_key,
            Body=json.dumps(archive_body, indent=2, default=str).encode("utf-8"),
            ContentType="application/json",
        )
        processed_ids.append(incident_id)

    return {
        "statusCode": 200,
        "processed_incidents": processed_ids,
        "table": INCIDENTS_TABLE,
        "bucket": ARCHIVE_BUCKET,
    }
