#!/usr/bin/env bash
set -euo pipefail

PROJECT_ID="${PROJECT_ID:?Set PROJECT_ID before running this script}"
REGION="${REGION:-us-central1}"
SLACK_BOT_TOKEN="${SLACK_BOT_TOKEN:?Set SLACK_BOT_TOKEN before running this script}"

gcloud config set project "${PROJECT_ID}"

gcloud functions deploy feedback-ingest \
  --gen2 \
  --runtime=python312 \
  --region="${REGION}" \
  --source=functions/ingest \
  --entry-point=publish_feedback \
  --trigger-http \
  --allow-unauthenticated \
  --set-env-vars="PROJECT_ID=${PROJECT_ID},FEEDBACK_TOPIC=feedback-topic"

gcloud functions deploy feedback-positive \
  --gen2 \
  --runtime=python312 \
  --region="${REGION}" \
  --source=functions/positive \
  --entry-point=process_positive_feedback \
  --trigger-http \
  --allow-unauthenticated \
  --set-env-vars="SLACK_BOT_TOKEN=${SLACK_BOT_TOKEN},SLACK_POSITIVE_CHANNEL=#followup"

gcloud functions deploy feedback-negative \
  --gen2 \
  --runtime=python312 \
  --region="${REGION}" \
  --source=functions/negative \
  --entry-point=process_negative_feedback \
  --trigger-http \
  --allow-unauthenticated \
  --set-env-vars="SLACK_BOT_TOKEN=${SLACK_BOT_TOKEN},SLACK_NEGATIVE_CHANNEL=#support"

POSITIVE_URL="$(gcloud functions describe feedback-positive --gen2 --region="${REGION}" --format="value(serviceConfig.uri)")"
NEGATIVE_URL="$(gcloud functions describe feedback-negative --gen2 --region="${REGION}" --format="value(serviceConfig.uri)")"

gcloud pubsub subscriptions update positive-sub --push-endpoint="${POSITIVE_URL}"
gcloud pubsub subscriptions update negative-sub --push-endpoint="${NEGATIVE_URL}"

gcloud functions describe feedback-ingest \
  --gen2 \
  --region="${REGION}" \
  --format="value(serviceConfig.uri)"
