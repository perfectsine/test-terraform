resource "tls_private_key" "this" {
  count = var.instance_count

  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "tls_cert_request" "this" {
  count = var.instance_count

  private_key_pem = tls_private_key.this[count.index].private_key_pem
  dns_names       = ["mongodb-${count.index}.${var.domain_name}"]

  subject {
    common_name         = "mongodb-${count.index}.${var.domain_name}"
    organization        = "DataRobot"
    organizational_unit = "MongoDB Server"
  }
}

resource "aws_acmpca_certificate" "this" {
  count = var.instance_count

  certificate_authority_arn   = var.private_ca_arn
  certificate_signing_request = tls_cert_request.this[count.index].cert_request_pem
  signing_algorithm           = "SHA256WITHRSA"
  validity {
    type  = "YEARS"
    value = 1
  }
}