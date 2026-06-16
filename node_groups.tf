locals {
  eks_node_ami        = "ami-0e297b3da43166128" # amazon-eks-node-coalfire-1.31-al2023-2025-07-29-22-38-20Z
  eks_node_kms_key_id = "arn:aws-us-gov:kms:us-gov-west-1:373618373934:key/8c5be36e-3112-4863-899e-d5de79457935"
}

# Required in the case where the KMS key is in a different AWS account
# https://docs.aws.amazon.com/autoscaling/ec2/userguide/key-policy-requirements-EBS-encryption.html#policy-example-cmk-cross-account-access
resource "aws_kms_grant" "eks_node" {
  name              = "grant"
  key_id            = local.eks_node_kms_key_id
  grantee_principal = "arn:${local.partition}:iam::${var.account}:role/aws-service-role/autoscaling.amazonaws.com/AWSServiceRoleForAutoScaling"
  operations        = ["Encrypt", "Decrypt", "ReEncryptFrom", "ReEncryptTo", "GenerateDataKey", "GenerateDataKeyWithoutPlaintext", "DescribeKey", "CreateGrant"]
}

locals {
  node_groups = {
    r-4x = {
      create                     = true
      ami_id                     = local.eks_node_ami
      instance_types             = ["r6i.4xlarge"]
      desired_size               = 1
      min_size                   = 0
      max_size                   = 100
      use_name_prefix            = false
      iam_role_use_name_prefix   = false
      enable_bootstrap_user_data = true
      cloudinit_post_nodeadm = [{
        content      = local.common_ec2_user_data
        content_type = "text/x-shellscript; charset=\"us-ascii\""
      }]
      iam_role_additional_policies = {
        AmazonSSMManagedInstanceCore = "arn:${local.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
      }
      block_device_mappings = {
        xvda = {
          device_name = "/dev/xvda"
          ebs = {
            volume_type           = "gp3"
            volume_size           = 200
            encrypted             = true
            kms_key_id            = local.eks_node_kms_key_id
            delete_on_termination = true
          }
        }
      }
      labels = {
        "datarobot.com/node-capability" = "cpu"
      }
      taints = {}
    }
  }
}