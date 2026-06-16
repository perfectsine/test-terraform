data "aws_route53_zone" "parent" {
  provider = aws.sts_mgmt
  name     = "sts.datarobotgov.com"
}


################################################################################
# CloudWatch
################################################################################

resource "aws_cloudwatch_log_group" "route53_query_logs" {
  name              = "/aws/route53/${local.domain_name}"
  retention_in_days = 90

  tags = local.tags
}

resource "aws_cloudwatch_log_resource_policy" "route53_query_logging_policy" {
  policy_name = "${var.name}-route53-query-logging-policy"
  policy_document = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowRoute53ToWriteLogs"
        Effect = "Allow"
        Principal = {
          Service = "route53.amazonaws.com"
        }
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.route53_query_logs.arn}:*"
      }
    ]
  })
}

resource "aws_route53_query_log" "dns" {
  zone_id                  = module.datarobot_infra.public_route53_zone_id
  cloudwatch_log_group_arn = aws_cloudwatch_log_group.route53_query_logs.arn
  depends_on = [
    aws_cloudwatch_log_resource_policy.route53_query_logging_policy
  ]
}

# propagate nameservers to parent zone
resource "aws_route53_record" "nameservers" {
  provider = aws.sts_mgmt

  zone_id = data.aws_route53_zone.parent.zone_id
  name    = local.domain_name
  type    = "NS"

  allow_overwrite = true
  ttl             = 172800

  records = module.datarobot_infra.public_route53_zone_name_servers
}


################################################################################
# DNSSEC
################################################################################

resource "aws_kms_key" "dnssec" {
  description              = "Asymmetric KMS key for DNSSEC key signing"
  enable_key_rotation      = false
  key_usage                = "SIGN_VERIFY"
  customer_master_key_spec = "ECC_NIST_P256"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${local.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "AllowRoute53DNSSEC"
        Effect = "Allow"
        Principal = {
          Service = "dnssec-route53.amazonaws.com"
        }
        Action = [
          "kms:DescribeKey",
          "kms:GetPublicKey",
          "kms:Sign",
          "kms:Verify"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" : data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "Allow Route 53 DNSSEC to CreateGrant"
        Effect = "Allow"
        Principal = {
          Service = "dnssec-route53.amazonaws.com"
        }
        Action   = "kms:CreateGrant"
        Resource = "*"
        Condition = {
          Bool = {
            "kms:GrantIsForAWSResource" : true
          }
        }
      },
      {
        Sid    = "AllowKeyAdministrators"
        Effect = "Allow"
        Principal = {
          AWS = data.aws_caller_identity.current.arn
        }
        Action = [
          "kms:DescribeKey",
          "kms:GetKeyRotationStatus",
          "kms:ListAliases",
          "kms:ListGrants",
          "kms:ListKeyPolicies",
          "kms:GetKeyPolicy",
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:GenerateDataKeyWithoutPlaintext",
          "kms:ReEncrypt*",
          "kms:ListResourceTags",
          "kms:CreateGrant",
          "kms:PutKeyPolicy",
          "kms:EnableKey",
          "kms:DisableKey",
          "kms:CreateAlias",
          "kms:UpdateAlias",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:DeleteAlias",
          "kms:UpdateKeyDescription",
          "kms:ScheduleKeyDeletion",
          "kms:CancelKeyDeletion",
          "kms:GetPublicKey",
          "kms:Sign",
          "kms:Verify"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(local.tags, {
    Name = "${var.name}-dnssec-kms-key"
  })
}

resource "aws_kms_alias" "dnssec" {
  name          = "alias/${var.name}-asymetric-dnssec-key"
  target_key_id = aws_kms_key.dnssec.key_id
}

resource "aws_route53_key_signing_key" "dnssec" {
  hosted_zone_id             = module.datarobot_infra.public_route53_zone_id
  name                       = "${var.name}-dnssec-ksk"
  status                     = "ACTIVE"
  key_management_service_arn = aws_kms_key.dnssec.arn
}

resource "aws_route53_record" "delegation_signer" {
  provider = aws.sts_mgmt

  zone_id = data.aws_route53_zone.parent.zone_id
  name    = local.domain_name
  type    = "DS"

  allow_overwrite = true
  ttl             = 300

  records = [
    aws_route53_key_signing_key.dnssec.ds_record
  ]
}

resource "aws_route53_hosted_zone_dnssec" "this" {
  hosted_zone_id = module.datarobot_infra.public_route53_zone_id
  depends_on = [
    aws_route53_key_signing_key.dnssec,
    aws_route53_record.delegation_signer
  ]
}

resource "aws_route53_resolver_dnssec_config" "vpc" {
  resource_id = module.datarobot_infra.vpc_id
}
