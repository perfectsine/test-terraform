resource "aws_wafv2_web_acl" "this" {
  name        = var.name
  description = "Web ACL for Datarobot ingress ALB"
  scope       = "REGIONAL"

  default_action {
    allow {}
  }

  rule {
    name     = "${var.name}-aws-common"
    priority = 1

    override_action {
      count {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = local.is_prod
      metric_name                = "${var.name}-aws-common"
      sampled_requests_enabled   = local.is_prod
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = local.is_prod
    metric_name                = "${var.name}-waf"
    sampled_requests_enabled   = local.is_prod
  }

  tags = local.tags
}