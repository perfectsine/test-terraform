provider "aws" {
  region            = local.region
  use_fips_endpoint = true

  assume_role {
    role_arn     = "arn:${local.partition}:iam::${var.account}:role/SingleTenantSAASRunnerRole"
    session_name = "aws-sts-deployment-tf-gitlab"
  }
}

provider "aws" {
  alias             = "failover"
  region            = local.failover_region
  use_fips_endpoint = true

  assume_role {
    role_arn     = "arn:${local.partition}:iam::${var.account}:role/SingleTenantSAASRunnerRole"
    session_name = "aws-sts-deployment-tf-gitlab"
  }
}

provider "aws" {
  alias             = "sts_mgmt"
  region            = local.sts_mgmt_region
  use_fips_endpoint = true

  assume_role {
    role_arn     = "arn:${local.partition}:iam::${local.sts_mgmt_account}:role/SingleTenantSAASRunnerRole"
    session_name = "aws-sts-deployment-tf-gitlab"
  }
}