variable "name" {
  description = "Short name used as a prefix, e.g. acme-prod."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.name))
    error_message = "name must be 3-20 lowercase letters, numbers or hyphens."
  }
}

variable "region" {
  type    = string
  default = "eu-west-2"
}

variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "az_count" {
  description = "Number of availability zones to spread subnets across."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "enable_nat_gateway" {
  description = "Create a single NAT gateway for private subnet egress (about $35/month plus data)."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Days to keep CloudTrail/Config logs in S3 and flow logs in CloudWatch."
  type        = number
  default     = 365
}

variable "alert_emails" {
  description = "Email addresses subscribed to security and budget alerts."
  type        = list(string)
  default     = []
}

variable "monthly_budget_usd" {
  type    = number
  default = 100
}

variable "enable_config_rules" {
  description = "Deploy a small set of AWS Config managed rules (charged per evaluation)."
  type        = bool
  default     = true
}

variable "github_repositories" {
  description = "GitHub repositories (owner/repo) allowed to assume the deploy role via OIDC. Empty to skip."
  type        = list(string)
  default     = []
}

variable "github_role_policy_arns" {
  description = "Managed policies attached to the GitHub deploy role."
  type        = list(string)
  default     = []
}

variable "tags" {
  type    = map(string)
  default = {}
}
