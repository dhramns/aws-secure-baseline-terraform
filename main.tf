data "aws_caller_identity" "current" {}

locals {
  tags = merge(var.tags, {
    project    = var.name
    managed_by = "terraform"
  })
}

module "network" {
  source = "./modules/network"

  name               = var.name
  vpc_cidr           = var.vpc_cidr
  az_count           = var.az_count
  enable_nat_gateway = var.enable_nat_gateway
  log_retention_days = var.log_retention_days
}

module "audit_logging" {
  source = "./modules/audit-logging"

  name                = var.name
  account_id          = data.aws_caller_identity.current.account_id
  region              = var.region
  log_retention_days  = var.log_retention_days
  enable_config_rules = var.enable_config_rules
}

module "threat_detection" {
  source = "./modules/threat-detection"

  name   = var.name
  region = var.region
}

module "alerting" {
  source = "./modules/alerting"

  name               = var.name
  kms_key_arn        = module.audit_logging.kms_key_arn
  alert_emails       = var.alert_emails
  monthly_budget_usd = var.monthly_budget_usd

  depends_on = [module.threat_detection]
}

module "github_oidc" {
  source = "./modules/github-oidc"
  count  = length(var.github_repositories) > 0 ? 1 : 0

  name         = var.name
  repositories = var.github_repositories
  policy_arns  = var.github_role_policy_arns
}
