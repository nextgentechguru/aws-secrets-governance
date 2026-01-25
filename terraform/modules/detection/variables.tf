# Variables for Detection Module

variable "unused_threshold_days" {
  description = "Number of days of inactivity before a secret is flagged as unused"
  type        = number
  default     = 90

  validation {
    condition     = var.unused_threshold_days > 0 && var.unused_threshold_days <= 365
    error_message = "Unused threshold must be between 1 and 365 days"
  }
}
