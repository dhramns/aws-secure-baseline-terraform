variable "name" {
  type = string
}

variable "account_id" {
  type = string
}

variable "region" {
  type = string
}

variable "log_retention_days" {
  type = number
}

variable "enable_config_rules" {
  type    = bool
  default = true
}
