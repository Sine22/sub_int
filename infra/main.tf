terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  required_services = toset([
    "artifactregistry.googleapis.com",
    "bigquery.googleapis.com",
    "cloudbuild.googleapis.com",
    "cloudfunctions.googleapis.com",
    "language.googleapis.com",
    "pubsub.googleapis.com",
    "run.googleapis.com",
  ])
}

resource "google_project_service" "required" {
  for_each = local.required_services

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_pubsub_topic" "feedback" {
  name = "feedback-topic"

  depends_on = [google_project_service.required]
}

resource "google_pubsub_subscription" "positive" {
  name  = "positive-sub"
  topic = google_pubsub_topic.feedback.id
}

resource "google_pubsub_subscription" "negative" {
  name  = "negative-sub"
  topic = google_pubsub_topic.feedback.id
}

resource "google_bigquery_dataset" "feedback" {
  count = var.enable_bigquery_subscription ? 1 : 0

  dataset_id = var.bigquery_dataset_id
  location   = var.bigquery_location

  depends_on = [google_project_service.required]
}

resource "google_bigquery_table" "feedback_messages" {
  count = var.enable_bigquery_subscription ? 1 : 0

  dataset_id = google_bigquery_dataset.feedback[0].dataset_id
  table_id   = var.bigquery_table_id

  schema = jsonencode([
    {
      name = "user_id"
      type = "STRING"
      mode = "REQUIRED"
    },
    {
      name = "message"
      type = "STRING"
      mode = "REQUIRED"
    }
  ])
}

data "google_project" "current" {
  project_id = var.project_id
}

resource "google_bigquery_table_iam_member" "pubsub_editor" {
  count = var.enable_bigquery_subscription ? 1 : 0

  project    = var.project_id
  dataset_id = google_bigquery_dataset.feedback[0].dataset_id
  table_id   = google_bigquery_table.feedback_messages[0].table_id
  role       = "roles/bigquery.dataEditor"
  member     = "serviceAccount:service-${data.google_project.current.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

resource "google_pubsub_subscription" "bigquery" {
  count = var.enable_bigquery_subscription ? 1 : 0

  name  = "feedback-bq-sub"
  topic = google_pubsub_topic.feedback.id

  bigquery_config {
    table            = "${var.project_id}.${google_bigquery_table.feedback_messages[0].dataset_id}.${google_bigquery_table.feedback_messages[0].table_id}"
    use_table_schema = true
  }

  depends_on = [google_bigquery_table_iam_member.pubsub_editor]
}

