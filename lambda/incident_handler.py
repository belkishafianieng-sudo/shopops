import datetime
import json
import os
import uuid

import boto3

dynamodb = boto3.resource("dynamodb")
s3 = boto3.client("s3")

TABLE_NAME = os.environ["TABLE_NAME"]
BUCKET_NAME = os.environ["BUCKET_NAME"]


def lambda_handler(event, context):
    sns = event["Records"][0]["Sns"]
    try:
        alarm = json.loads(sns["Message"])
    except ValueError:
        alarm = {"AlarmName": "manual-message", "NewStateReason": sns["Message"]}

    incident_id = str(uuid.uuid4())
    incident = {
        "id": incident_id,
        "alarm": alarm.get("AlarmName", "unknown"),
        "state": alarm.get("NewStateValue", "unknown"),
        "reason": alarm.get("NewStateReason", ""),
        "received_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
    }

    # 1) écrire l'incident dans DynamoDB
    dynamodb.Table(TABLE_NAME).put_item(Item=incident)

    # 2) sauvegarder un rapport JSON dans S3
    s3.put_object(
        Bucket=BUCKET_NAME,
        Key=f"incidents/{incident_id}.json",
        Body=json.dumps(incident, indent=2),
        ContentType="application/json",
    )

    return {"statusCode": 200, "incident_id": incident_id}