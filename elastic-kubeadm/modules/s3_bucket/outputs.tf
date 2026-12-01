output "k8s_bootstrap_bucket_id" {
  value = aws_s3_bucket.k8s_bootstrap.id
}

output "k8s_bootstrap_bucket_arn" {
  value = aws_s3_bucket.k8s_bootstrap.arn
}
