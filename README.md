# DataRobot STS Tenant Infrastructure

## Structure
The top-level directory contains the root Terraform module used to create a new STS tenant.

- `tenants` contains all tenant-specific information.
- `modules` contains submodules called by the root Terraform module
- `templates` contains various `tftpl` files used by the Terraform module

## Onboarding a new STS tenant
1. Create a new account for the STS tenant.

2. Create a Terraform state S3 bucket within that account.
```
aws s3 mb s3://<tenant-name> --region <region>
```

3. Provide access for the Gitlab runners to assume the `SingleTenantSAASRunnerRole`.
```
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "Statement1",
            "Effect": "Allow",
            "Principal": {
                "AWS": "arn:aws-us-gov:iam::373618373934:user/terraform"
            },
            "Action": "sts:AssumeRole"
        }
    ]
}
```

4. Add the account to the STS Management Account's (`247156523568`) ECR's policy.
```
{
  "Sid": "STSTenantRead",
  "Effect": "Allow",
  "Principal": {
    "AWS": [
      "arn:aws-us-gov:iam::<tenant-account-id>:root"
    ]
  },
  "Action": [
    "ecr:BatchGetImage",
    "ecr:GetDownloadUrlForLayer",
    "ecr:BatchImportUpstreamImage"
  ],
  "Resource": "arn:aws-us-gov:ecr:us-gov-west-1:247156523568:repository/sts/*"
}
```

5. Add a new directory in `tenants` for the new tenant including a `backend.config` and `terraform.tfvars` and check in the change.

6. Add the tenant name to the `.gitlab-ci.yml` `tenant` input options.

7. In GitLab, navigate to `Builds` -> `Pipelines` and select the button for `New Pipeline`. Select your new tenant from the drop-down list and click the `New Pipeline` button. First, a `terraform plan` job will run. Once that is complete, you will have to manually run the `terraform apply` job.