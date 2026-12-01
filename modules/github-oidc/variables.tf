variable "name" {
  type = string
}

variable "repositories" {
  description = "owner/repo strings allowed to assume the role."
  type        = list(string)
}

variable "policy_arns" {
  type    = list(string)
  default = []
}
