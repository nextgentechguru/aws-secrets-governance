# Variables for Remediation Module

variable "prod_recovery_window_days" {
  description = "Recovery window in days for production secrets before permanent deletion"
  type        = number
  default     = 30

  validation {
    condition     = var.prod_recovery_window_days >= 7 && var.prod_recovery_window_days <= 30
    error_message = "Production recovery window must be between 7 and 30 days"
  }
}
