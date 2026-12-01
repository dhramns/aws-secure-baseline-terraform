output "bucket_name" {
  value = aws_s3_bucket.audit.id
}

output "kms_key_arn" {
  value = aws_kms_key.audit.arn
}

output "trail_arn" {
  value = aws_cloudtrail.this.arn
}
