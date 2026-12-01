resource "aws_sns_topic" "security" {
  name              = "${var.name}-security-alerts"
  kms_master_key_id = var.kms_key_arn
}

data "aws_iam_policy_document" "topic" {
  statement {
    sid       = "AllowEventBridgeAndBudgets"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.security.arn]

    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com", "budgets.amazonaws.com"]
    }
  }
}

resource "aws_sns_topic_policy" "security" {
  arn    = aws_sns_topic.security.arn
  policy = data.aws_iam_policy_document.topic.json
}

resource "aws_sns_topic_subscription" "email" {
  for_each = toset(var.alert_emails)

  topic_arn = aws_sns_topic.security.arn
  protocol  = "email"
  endpoint  = each.value
}

# ---------------------------------------------------------------------------
# EventBridge rules -> SNS, with readable messages via input transformers
# ---------------------------------------------------------------------------

locals {
  rules = {
    guardduty-high = {
      description = "GuardDuty finding with severity 7 or higher"
      pattern = {
        source        = ["aws.guardduty"]
        "detail-type" = ["GuardDuty Finding"]
        detail        = { severity = [{ numeric = [">=", 7] }] }
      }
      paths = {
        severity = "$.detail.severity"
        type     = "$.detail.type"
        title    = "$.detail.title"
        account  = "$.account"
        region   = "$.region"
      }
      template = "\"[GuardDuty] severity <severity> in <account>/<region>: <type> - <title>\""
    }

    securityhub-critical = {
      description = "New, active CRITICAL Security Hub finding"
      pattern = {
        source        = ["aws.securityhub"]
        "detail-type" = ["Security Hub Findings - Imported"]
        detail = {
          findings = {
            Severity    = { Label = ["CRITICAL"] }
            Workflow    = { Status = ["NEW"] }
            RecordState = ["ACTIVE"]
          }
        }
      }
      paths = {
        title   = "$.detail.findings[0].Title"
        account = "$.account"
        region  = "$.region"
      }
      template = "\"[Security Hub] CRITICAL in <account>/<region>: <title>\""
    }

    root-activity = {
      description = "Any API call or console sign-in made with the root user"
      pattern = {
        "detail-type" = ["AWS API Call via CloudTrail", "AWS Console Sign In via CloudTrail"]
        detail        = { userIdentity = { type = ["Root"] } }
      }
      paths = {
        event   = "$.detail.eventName"
        ip      = "$.detail.sourceIPAddress"
        account = "$.account"
      }
      template = "\"[ROOT USER] <event> from <ip> in account <account>. If this was not you, rotate root credentials now.\""
    }

    iam-policy-change = {
      description = "IAM policy or access key changes"
      pattern = {
        source        = ["aws.iam"]
        "detail-type" = ["AWS API Call via CloudTrail"]
        detail = {
          eventName = [
            "CreateAccessKey", "AttachUserPolicy", "AttachRolePolicy", "PutUserPolicy",
            "PutRolePolicy", "CreatePolicyVersion", "UpdateAssumeRolePolicy",
          ]
        }
      }
      paths = {
        event = "$.detail.eventName"
        actor = "$.detail.userIdentity.arn"
      }
      template = "\"[IAM] <event> by <actor>\""
    }
  }
}

resource "aws_cloudwatch_event_rule" "this" {
  for_each = local.rules

  name          = "${var.name}-${each.key}"
  description   = each.value.description
  event_pattern = jsonencode(each.value.pattern)
}

resource "aws_cloudwatch_event_target" "sns" {
  for_each = local.rules

  rule = aws_cloudwatch_event_rule.this[each.key].name
  arn  = aws_sns_topic.security.arn

  input_transformer {
    input_paths    = each.value.paths
    input_template = each.value.template
  }
}

# ---------------------------------------------------------------------------
# Budget
# ---------------------------------------------------------------------------

resource "aws_budgets_budget" "monthly" {
  name         = "${var.name}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator       = "GREATER_THAN"
    threshold                 = 80
    threshold_type            = "PERCENTAGE"
    notification_type         = "ACTUAL"
    subscriber_sns_topic_arns = [aws_sns_topic.security.arn]
  }

  notification {
    comparison_operator       = "GREATER_THAN"
    threshold                 = 100
    threshold_type            = "PERCENTAGE"
    notification_type         = "FORECASTED"
    subscriber_sns_topic_arns = [aws_sns_topic.security.arn]
  }
}
