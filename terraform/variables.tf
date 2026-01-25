# Variables for AWS Secrets Governance

variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "unused_threshold_days" {
  description = "Number of days of inactivity before a secret is flagged as unused"
  type        = number
  default     = 90

  validation {
    condition     = var.unused_threshold_days > 0 && var.unused_threshold_days <= 365
    error_message = "Unused threshold must be between 1 and 365 days"
  }
}

variable "prod_recovery_window_days" {
  description = "Recovery window in days for production secrets before permanent deletion"
  type        = number
  default     = 30

  validation {
    condition     = var.prod_recovery_window_days >= 7 && var.prod_recovery_window_days <= 30
    error_message = "Production recovery window must be between 7 and 30 days"
  }
}

variable "notification_email" {
  description = "Email address for compliance notifications (leave empty to disable SNS notifications)"
  type        = string
  default     = ""

  validation {
    condition     = var.notification_email == "" || can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", var.notification_email))
    error_message = "notification_email must be a valid email address or empty string"
  }
}
