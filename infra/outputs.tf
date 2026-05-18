output "topic_name" {
  value = google_pubsub_topic.feedback.name
}

output "positive_subscription" {
  value = google_pubsub_subscription.positive.name
}

output "negative_subscription" {
  value = google_pubsub_subscription.negative.name
}

output "bigquery_subscription" {
  value = var.enable_bigquery_subscription ? google_pubsub_subscription.bigquery[0].name : null
}

