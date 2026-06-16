module "datarobot_infra" {
  source = "datarobot-oss/dr-infra/aws"

  name                  = var.name
  domain_name           = local.domain_name
  availability_zones    = local.azs
  network_address_space = var.vpc_cidr

  network_enable_vpc_flow_logs                      = local.is_prod
  network_vpc_flow_log_retention                    = 90
  network_firewall                                  = true
  network_firewall_create_logging_configuration     = local.is_prod
  # network_firewall_policy_stateless_default_actions = ["aws:drop"]  
  network_firewall_policy_stateful_rule_group_reference = {
    default = { resource_arn = module.network_firewall_rule_group_stateful.arn }
  }

  network_endpoints = [
    {
      service      = "s3"
      service_type = "Gateway"
    },
    {
      service = "ec2"
    },
    {
      service = "ecr-fips.api"
    },
    {
      service = "ecr-fips.dkr"
    },
    {
      service = "logs"
    },
    {
      service = "sts"
    },
    {
      service = "elasticloadbalancing"
    },
    {
      service = "autoscaling"
    },
    {
      service = "secretsmanager-fips"
    },
    {
      service = "route53resolver"
    },
    {
      service = "bedrock-runtime-fips"
    },
    {
      service = "ssm"
    },
    {
      service = "ssmmessages"
    },
    {
      service = "ec2messages"
    }
  ]

  container_registry_repos_force_destroy = !local.is_prod
  storage_force_destroy                  = !local.is_prod
  datarobot_namespace                    = local.dr_namespace

  create_postgres                         = true
  postgres_name                           = var.name
  postgres_additional_ingress_cidr_blocks = concat(local.gl_runner_cidrs, [local.nessus_scanner_cidr])
  postgres_create_route53_cname_record    = false
  postgres_parameters = [
    {
      name  = "password_encryption"
      value = "scram-sha-256"
    },
    {
      name  = "rds.force_ssl"
      value = 1
    },
    {
      name         = "ssl_min_protocol_version"
      value        = "TLSv1.2"
      apply_method = "pending-reboot"
    },
    {
      name         = "shared_preload_libraries"
      value        = "pgaudit"
      apply_method = "pending-reboot"
    },
    {
      name         = "pgaudit.log"
      value        = "ddl,write"
      apply_method = "pending-reboot"
    }
  ]

  create_redis                            = true
  redis_engine_version                    = "7.0"
  redis_node_type                         = "cache.t3.medium"
  create_mongodb                          = false # no mongo atlas

  kubernetes_cluster_version = "1.31"
  kubernetes_node_groups     = local.node_groups
  kubernetes_cluster_access_entries = var.eks_admin_role_name != null ? {
    dradmin = {
      kubernetes_groups = []
      principal_arn     = "arn:${local.partition}:iam::${var.account}:role/aws-reserved/sso.amazonaws.com/${local.region}/${var.eks_admin_role_name}"

      policy_associations = {
        cluster_admin = {
          policy_arn = "arn:${local.partition}:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  } : {}

  # kubernetes_cluster_endpoint_public_access_cidrs = [
  #   "137.83.250.38/32"
  # ]

  kubernetes_node_security_group_additional_rules = {
    ingress_nexpose = {
      description = "Ingress SSH traffic from nexpose scanner"
      from_port   = 22
      to_port     = 22
      cidr_blocks = [local.nexpose_scanner_cidr]
    }
  }

  aws_ebs_csi_driver_version = "2.26.1"
  aws_ebs_csi_driver_values_overrides = templatefile("${path.module}/templates/aws_ebs_csi_driver.tftpl", {
    registry_url = local.sts_mgmt_ecr
  })

  aws_load_balancer_controller_values_overrides = templatefile("${path.module}/templates/aws_load_balancer_controller.tftpl",{
    registry_url = local.sts_mgmt_ecr
  })

  cert_manager_letsencrypt_clusterissuers = true
  cert_manager_letsencrypt_email_address  = "support@datarobotgov.com"
  cert_manager_values_overrides = templatefile("${path.module}/templates/cert_manager.tftpl",{
    registry_url = local.sts_mgmt_ecr
  })

  cluster_autoscaler_values_overrides = templatefile("${path.module}/templates/cluster_autoscaler.tftpl",{
    registry_url = local.sts_mgmt_ecr
  })

  descheduler_values_overrides = templatefile("${path.module}/templates/descheduler.tftpl",{
    registry_url = local.sts_mgmt_ecr
  })

  external_dns_values_overrides = templatefile("${path.module}/templates/external_dns.tftpl", {
    registry_url = local.sts_mgmt_ecr
    txt_owner_id = var.name
  })

  external_secrets                      = true
  external_secrets_version              = "0.11.0"
  external_secrets_secrets_manager_arns = ["arn:${local.partition}:secretsmanager:${local.region}:${var.account}:secret:/sts/${var.name}/*"]
  external_secrets_values_overrides     = templatefile("${path.module}/templates/external_secrets.tftpl",{
    registry_url = local.sts_mgmt_ecr
  })

  ingress_nginx_use_acm_cert = false
  internet_facing_ingress_lb = false
  ingress_nginx_values_overrides = templatefile("${path.module}/templates/ingress_nginx.tftpl",{
    registry_url = local.sts_mgmt_ecr
  })

  kyverno          = true
  kyverno_version  = "3.2.7"
  kyverno_policies = false
  kyverno_values_overrides = templatefile("${path.module}/templates/kyverno.tftpl", {
    registry_url = local.sts_mgmt_ecr
  })

  kyverno_notation_aws                    = true
  kyverno_notation_aws_signer_profile_arn = "arn:aws:signer:us-east-1:883986434461:/signing-profiles/dr_artifacts_20241231162516984400000001"
  kyverno_policy_failure_policy           = "Ignore"
  kyverno_notation_aws_values_overrides = templatefile("${path.module}/templates/kyverno_notation_aws.tftpl", {
    registry_url = local.sts_mgmt_ecr
  })

  metrics_server_values_overrides = templatefile("${path.module}/templates/metrics_server.tftpl",{
    registry_url = local.sts_mgmt_ecr
  })

  tags = local.tags
}

module "private_ca" {
  source = "./modules/private_ca"

  subject_common_name = local.domain_name

  tags = local.tags
}

module "mongodb" {
  source = "./modules/mongodb"

  name                     = var.name
  account                  = var.account
  partition                = local.partition
  region                   = local.region
  vpc_id                   = module.datarobot_infra.vpc_id
  vpc_cidr                 = module.datarobot_infra.vpc_cidr_block
  azs                      = slice(data.aws_availability_zones.available.names, 0, local.azs)
  subnets                  = module.datarobot_infra.vpc_private_subnets
  dns_zone_id              = module.datarobot_infra.private_route53_zone_id
  domain_name              = local.domain_name
  private_ca_arn           = module.private_ca.arn
  instance_ami             = "ami-004cccaa28a7c461a" # rhel8-coalfire-2025-06-20-15-53-27Z
  scanner_cidr             = local.nexpose_scanner_cidr
  additional_ec2_user_data = local.common_ec2_user_data
  tags                     = local.tags
}

# Pulled from current STS config. We could probably tighten by reviewing:
# https://docs.aws.amazon.com/emr/latest/ManagementGuide/emr-man-sec-groups.html
resource "aws_security_group" "csp_batch" {
  name   = "${var.name}-csp-batch"
  vpc_id = module.datarobot_infra.vpc_id
  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [module.datarobot_infra.vpc_cidr_block]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "local_sensitive_file" "base_datarobot_prime_values" {
  filename = "${path.module}/base_datarobot_prime_values.yaml"
  content = templatefile("${path.module}/templates/base_datarobot_prime_values.tftpl", {
    container_registry = local.sts_mgmt_ecr
  })
}

resource "local_sensitive_file" "tenant_datarobot_prime_values" {
  filename = "${path.module}/${var.name}_datarobot_prime_values.yaml"
  content = templatefile("${path.module}/templates/tenant_datarobot_prime_values.tftpl", {
    name              = var.name
    account           = var.account
    region            = local.region
    vpc_cidr          = module.datarobot_infra.vpc_cidr_block
    domain            = aws_route53_record.app_alb.fqdn
    dr_namespace      = local.dr_namespace
    s3_bucket         = module.datarobot_infra.s3_bucket_id
    s3_cidrs          = data.aws_ec2_managed_prefix_list.s3.entries[*].cidr
    app_role_arn      = module.datarobot_infra.app_role_arn
    genai_role_arn    = module.datarobot_infra.genai_role_arn
    mongodb_endpoint  = module.mongodb.fqdn
    mongodb_cidrs     = module.datarobot_infra.vpc_private_subnets_cidr_blocks
    postgres_endpoint = module.datarobot_infra.postgres_endpoint
    postgres_cidrs    = module.datarobot_infra.vpc_intra_subnets_cidr_blocks
    redis_endpoint    = module.datarobot_infra.redis_endpoint
    redis_cidrs       = module.datarobot_infra.vpc_intra_subnets_cidr_blocks
    ibs_registry      = "${var.account}.dkr.ecr-fips.${local.region}.amazonaws.com"
    ibs_repository    = var.name
    spark_subnets     = "[${join(",", [for i in module.datarobot_infra.vpc_private_subnets : "\"${i}\""])}]"
    spark_sg          = "[\"${aws_security_group.csp_batch.id}\"]"
    datarobot_license = var.datarobot_license
  })
}