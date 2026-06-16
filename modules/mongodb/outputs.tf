output "fqdn" {
  value = aws_route53_record.mongo_dns_seed_rs.fqdn
}

output "password" {
  value     = random_password.mongo.result
  sensitive = true
}

output "data_ebs_volume_arns" {
  value = aws_ebs_volume.data[*].arn
}