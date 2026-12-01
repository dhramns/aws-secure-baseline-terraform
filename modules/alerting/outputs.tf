output "topic_arn" {
  value = aws_sns_topic.security.arn
}

output "event_rule_names" {
  value = [for r in aws_cloudwatch_event_rule.this : r.name]
}
