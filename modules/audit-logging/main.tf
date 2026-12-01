locals {
  trail_name = "${var.name}-org-trail"
  # Built from parts so the KMS and bucket policies can reference it before the trail exists.
  trail_arn = "arn:aws:cloudtrail:${var.region}:${var.account_id}:trail/${local.trail_name}"

  config_rules = {
    s3-public-read-prohibited  = "S3_BUCKET_PUBLIC_READ_PROHIBITED"
    s3-ssl-requests-only       = "S3_BUCKET_SSL_REQUESTS_ONLY"
    ebs-encrypted-volumes      = "ENCRYPTED_VOLUMES"
    root-mfa-enabled           = "ROOT_ACCOUNT_MFA_ENABLED"
    iam-user-mfa-enabled       = "MFA_ENABLED_FOR_IAM_CONSOLE_ACCESS"
    restricted-ssh             = "INCOMING_SSH_DISABLED"
    cloudtrail-enabled         = "CLOUD_TRAIL_ENABLED"
    vpc-flow-logs-enabled      = "VPC_FLOW_LOGS_ENABLED"
    access-keys-rotated        = "ACCESS_KEYS_ROTATED"
    iam-no-inline-admin-policy = "IAM_POLICY_NO_STATEMENTS_WITH_ADMIN_ACCESS"
  }
}

# ---------------------------------------------------------------------------
# CloudTrail: every region, global services, tamper-evident log files
# ---------------------------------------------------------------------------

resource "aws_cloudtrail" "this" {
  name                          = local.trail_name
  s3_bucket_name                = aws_s3_bucket.audit.id
  s3_key_prefix                 = "cloudtrail"
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true
  kms_key_id                    = aws_kms_key.audit.arn

  depends_on = [aws_s3_bucket_policy.audit]
}

# ---------------------------------------------------------------------------
# AWS Config: record everything, deliver to the audit bucket
# ---------------------------------------------------------------------------

data "aws_iam_policy_document" "config_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["config.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "config" {
  name               = "${var.name}-aws-config"
  assume_role_policy = data.aws_iam_policy_document.config_assume.json
}

resource "aws_iam_role_policy_attachment" "config" {
  role       = aws_iam_role.config.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWS_ConfigRole"
}

data "aws_iam_policy_document" "config_kms" {
  statement {
    actions   = ["kms:GenerateDataKey", "kms:Decrypt"]
    resources = [aws_kms_key.audit.arn]
  }
}

resource "aws_iam_role_policy" "config_kms" {
  name   = "use-audit-kms-key"
  role   = aws_iam_role.config.id
  policy = data.aws_iam_policy_document.config_kms.json
}

resource "aws_config_configuration_recorder" "this" {
  name     = "${var.name}-recorder"
  role_arn = aws_iam_role.config.arn

  recording_group {
    all_supported                 = true
    include_global_resource_types = true
  }
}

resource "aws_config_delivery_channel" "this" {
  name           = "${var.name}-delivery"
  s3_bucket_name = aws_s3_bucket.audit.id
  s3_key_prefix  = "config"
  s3_kms_key_arn = aws_kms_key.audit.arn

  depends_on = [aws_config_configuration_recorder.this, aws_s3_bucket_policy.audit]
}

resource "aws_config_configuration_recorder_status" "this" {
  name       = aws_config_configuration_recorder.this.name
  is_enabled = true

  depends_on = [aws_config_delivery_channel.this]
}

resource "aws_config_config_rule" "managed" {
  for_each = var.enable_config_rules ? local.config_rules : {}

  name = "${var.name}-${each.key}"

  source {
    owner             = "AWS"
    source_identifier = each.value
  }

  depends_on = [aws_config_configuration_recorder_status.this]
}
