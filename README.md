# Feedback Pub/Sub Pipeline

This project creates a small Google Cloud feedback pipeline:

- HTTP Cloud Run Function receives `{ "user_id": "email_username", "message": "text" }`
- The message is published to Pub/Sub topic `feedback-topic`
- Two Pub/Sub push-triggered functions analyze sentiment with Cloud Natural Language
- Positive feedback alerts Slack channel `#followup`
- Negative feedback alerts Slack channel `#support`
- Neutral feedback is acknowledged with no Slack alert
- Optional BigQuery subscription stores raw JSON messages with `user_id` and `message`

## Files

- `infra/` - Terraform for Pub/Sub topic, subscriptions, APIs, and optional BigQuery subscription
- `functions/ingest/` - HTTP function that publishes feedback
- `functions/positive/` - Pub/Sub function that alerts `#followup` for positive feedback
- `functions/negative/` - Pub/Sub function that alerts `#support` for negative feedback
- `scripts/deploy.sh` - deploy helper for the three Cloud Run Functions

## Prerequisites

Install and authenticate:

```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project YOUR_PROJECT_ID
```

Slack alerts use a bot token with `chat:write` permission:

```bash
export SLACK_BOT_TOKEN="xoxb-..."
```

## 1. Create Infrastructure

```bash
cd infra
terraform init
terraform apply -var="project_id=YOUR_PROJECT_ID" -var="region=us-central1"
```

This creates:

- Pub/Sub topic: `feedback-topic`
- Subscriptions: `positive-sub`, `negative-sub`

## 2. Optional BigQuery Subscription

To also create a BigQuery dataset, table, and Pub/Sub BigQuery subscription:

```bash
cd infra
terraform apply \
  -var="project_id=YOUR_PROJECT_ID" \
  -var="region=us-central1" \
  -var="enable_bigquery_subscription=true"
```

BigQuery table schema:

```json
[
  { "name": "user_id", "type": "STRING", "mode": "REQUIRED" },
  { "name": "message", "type": "STRING", "mode": "REQUIRED" }
]
```

## 3. Deploy Cloud Run Functions

From the project root:

```bash
PROJECT_ID=YOUR_PROJECT_ID REGION=us-central1 ./scripts/deploy.sh
```

The deploy script prints the ingest URL after deployment. You can also fetch it later:

```bash
gcloud functions describe feedback-ingest \
  --gen2 \
  --region=us-central1 \
  --format="value(serviceConfig.uri)"
```

## 4. Test With Postman

Create a `POST` request to the ingest function URL.

Headers:

```text
Content-Type: application/json
```

Positive body:

```json
{
  "user_id": "sara",
  "message": "This product is excellent and the support team was very helpful."
}
```

Neutral body:

```json
{
  "user_id": "mike",
  "message": "I received the package today."
}
```

Negative body:

```json
{
  "user_id": "lee",
  "message": "The service was terrible and I am very disappointed."
}
```

Expected result:

- Positive request posts to `#followup`
- Neutral request posts nowhere
- Negative request posts to `#support`

`positive-sub` and `negative-sub` both receive the same topic messages. Each function analyzes the message and only sends a Slack alert when the sentiment matches its purpose.
# sub_int
