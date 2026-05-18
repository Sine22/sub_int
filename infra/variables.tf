variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "Google Cloud region for services."
  type        = string
  default     = "us-central1"
}

variable "enable_bigquery_subscription" {
  description = "Create BigQuery table and a Pub/Sub BigQuery subscription."
  type        = bool
  default     = false
}

variable "bigquery_dataset_id" {
  description = "BigQuery dataset used when enable_bigquery_subscription is true."
  type        = string
  default     = "feedback_dataset"
}

variable "bigquery_table_id" {
  description = "BigQuery table used when enable_bigquery_subscription is true."
  type        = string
  default     = "feedback_messages"
}

variable "bigquery_location" {
  description = "BigQuery dataset location."
  type        = string
  default     = "US"
}

