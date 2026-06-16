module "alb" {
  source = "terraform-aws-modules/alb/aws"

  name    = "${var.name}-alb"
  vpc_id  = module.datarobot_infra.vpc_id
  subnets = module.datarobot_infra.vpc_public_subnets

  associate_web_acl = true
  web_acl_arn       = aws_wafv2_web_acl.this.arn

  security_group_ingress_rules = {
    all_http = {
      from_port   = 80
      to_port     = 80
      ip_protocol = "tcp"
      description = "HTTP web traffic"
      cidr_ipv4   = "0.0.0.0/0"
    }
    all_https = {
      from_port   = 443
      to_port     = 443
      ip_protocol = "tcp"
      description = "HTTPS web traffic"
      cidr_ipv4   = "0.0.0.0/0"
    }
  }
  security_group_egress_rules = {
    all-vpc = {
      ip_protocol = "-1"
      description = "traffic to VPC"
      cidr_ipv4   = module.datarobot_infra.vpc_cidr_block
    }
  }

  listeners = {
    http-https-redirect = {
      port     = 80
      protocol = "HTTP"
      redirect = {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
    https = {
      port            = 443
      protocol        = "HTTPS"
      ssl_policy      = "ELBSecurityPolicy-TLS13-1-2-FIPS-2023-04"
      certificate_arn = module.datarobot_infra.acm_certificate_arn

      forward = {
        target_group_key = "ingress-nlb"
      }
    }
  }

  target_groups = {
    ingress-nlb = {
      name              = "${var.name}-ingress-nlb"
      port              = 443
      protocol          = "HTTPS"
      target_type       = "ip"
      create_attachment = false

      health_check = {
        enabled  = true
        protocol = "HTTP"
        path     = "/healthz"
        matcher  = "200"
      }
    }
  }

  tags = local.tags
}

data "aws_network_interfaces" "nlb" {
  filter {
    name   = "description"
    values = ["ELB ${module.datarobot_infra.ingress_lb_arn_suffix}"]
  }
  filter {
    name   = "status"
    values = ["in-use"]
  }
}

data "aws_network_interface" "nlb" {
  count = local.azs

  id = data.aws_network_interfaces.nlb.ids[count.index]
}

resource "aws_lb_target_group_attachment" "nlb" {
  count = local.azs

  target_group_arn = module.alb.target_groups["ingress-nlb"].arn
  target_id        = data.aws_network_interface.nlb[count.index].private_ip
  port             = 443
}

resource "aws_route53_record" "app_alb" {
  zone_id = module.datarobot_infra.public_route53_zone_id
  name    = "app"
  type    = "A"

  alias {
    name                   = module.alb.dns_name
    zone_id                = module.alb.zone_id
    evaluate_target_health = false
  }
}