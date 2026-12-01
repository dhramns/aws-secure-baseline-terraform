output "vpc_id" {
  value = module.network.vpc_id
}

output "private_subnet_ids" {
  value = module.network.private_subnet_ids
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "audit_bucket" {
  description = "S3 bucket holding CloudTrail and AWS Config logs."
  value       = module.audit_logging.bucket_name
}

output "security_alerts_topic_arn" {
  value = module.alerting.topic_arn
}

output "github_deploy_role_arn" {
  description = "Use as role-to-assume in aws-actions/configure-aws-credentials."
  value       = try(module.github_oidc[0].role_arn, null)
}
