# Variables for Governance Module

variable "remediation_role_arn" {
  description = "ARN of the IAM role for SSM Automation to assume for remediation"
  type        = string

  validation {
    condition     = can(regex("^arn:aws:iam::[0-9]{12}:role/", var.remediation_role_arn))
    error_message = "remediation_role_arn must be a valid IAM role ARN"
  }
}

variable "notification_email" {
  description = "Email address for compliance notifications (leave empty to disable)"
  type        = string
  default     = ""

  validation {
    condition     = var.notification_email == "" || can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", var.notification_email))
    error_message = "notification_email must be a valid email address or empty string"
  }
}
