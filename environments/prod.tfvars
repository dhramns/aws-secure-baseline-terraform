name               = "acme-prod"
region             = "eu-west-2"
vpc_cidr           = "10.20.0.0/16"
az_count           = 3
enable_nat_gateway = true
log_retention_days = 365

alert_emails       = ["security@example.com"]
monthly_budget_usd = 300

github_repositories     = ["dhramns/aws-serverless-api"]
github_role_policy_arns = ["arn:aws:iam::aws:policy/PowerUserAccess"]

tags = {
  owner       = "platform-team"
  cost_centre = "cc-1001"
}
