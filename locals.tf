locals { 
  domain_name     = "${var.name}.sts.datarobotgov.com"
  is_prod         = var.environment != "dev"
  region          = "us-gov-west-1"
  failover_region = "us-gov-east-1"
  partition       = "aws-us-gov"
  azs             = 2
  dr_namespace    = "dr-core"

  sts_mgmt_account     = "247156523568"
  sts_mgmt_region      = "us-gov-west-1" 
  sts_mgmt_ecr         = "${local.sts_mgmt_account}.dkr.ecr-fips.${local.sts_mgmt_region}.amazonaws.com"
  cf_mgmt_account_id   = "373618373934"
  gl_runner_cidrs      = ["10.0.9.170/32", "10.0.8.74/32"]
  # nexpose_scanner_cidr = "10.0.6.21/32" # coalfire nexpose scanner engine host is currently not working
  nexpose_scanner_cidr = "10.0.6.32/32" # coalfire nexpose console host
  nessus_scanner_cidr  = "10.0.6.52/32"

  common_ec2_user_data = templatefile("${path.module}/common_ec2_user_data.sh", {
    svc-nexpose-pw = nonsensitive(random_password.nexpose.result)
  })

  tags = {
    contact     = "100915"
    cost-center = "fleet-management"
    customer    = var.name
    environment = var.environment
    managed-by  = "terraform"
  }
}