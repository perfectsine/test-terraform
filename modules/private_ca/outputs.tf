output "arn" {
  description = "ARN of the certificate authority"
  value       = aws_acmpca_certificate_authority.this.arn
}

output "root_certificate" {
  description = "PEM-encoded certificate authority (CA) certificate"
  value       = aws_acmpca_certificate.root.certificate
}
