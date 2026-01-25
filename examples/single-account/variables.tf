# Variables for Single Account Deployment

variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-1"
}

variable "unused_threshold_days" {
  description = "Days of inactivity before secret is flagged"
  type        = number
  default     = 90
}

variable "prod_recovery_window_days" {
  description = "Recovery window for prod secret deletion"
  type        = number
  default     = 30
}

variable "notification_email" {
  description = "Email for cleanup notifications (leave empty to disable)"
  type        = string
  default     = ""
}
