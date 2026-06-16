module "network_firewall_rule_group_stateful" {
  source = "terraform-aws-modules/network-firewall/aws//modules/rule-group"

  name        = "${var.name}-stateful-https-egress"
  description = "Allowed stateful egress traffic from VPC to HTTPS targets"
  type        = "STATEFUL"
  capacity    = 100

  rule_group = {
    rules_source = {
      rules_source_list = {
        generated_rules_type = "ALLOWLIST"
        target_types         = ["TLS_SNI"]
        targets              = [
          "repo.mongodb.com"
        ]
      }
    }
  }

  tags = local.tags
}