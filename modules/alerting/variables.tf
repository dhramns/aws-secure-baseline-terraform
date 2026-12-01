variable "name" {
  type = string
}

variable "kms_key_arn" {
  description = "CMK used to encrypt the SNS topic. Its key policy must allow events and budgets."
  type        = string
}

variable "alert_emails" {
  type    = list(string)
  default = []
}

variable "monthly_budget_usd" {
  type = number
}
