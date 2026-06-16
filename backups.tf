data "aws_iam_policy_document" "backup_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "backup" {
  name               = "${var.name}-backup"
  assume_role_policy = data.aws_iam_policy_document.backup_assume_role.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "backup_policy" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_backup_vault" "this" {
  name = var.name
  tags = local.tags
}

resource "aws_backup_vault" "failover" {
  provider = aws.failover

  name = "${var.name}-failover"
  tags = local.tags
}

resource "aws_backup_plan" "this" {
  name = var.name
  rule {
    rule_name         = var.name
    target_vault_name = aws_backup_vault.this.id
    schedule          = "cron(0 0/4 * * ? *)" # every 4 hours

    lifecycle {
      delete_after = 90 # days
    }

    copy_action {
      destination_vault_arn = aws_backup_vault.failover.arn
      
      lifecycle {
        delete_after = 90 # days
      }
    }
  }
}

resource "aws_backup_selection" "this" {
  name         = var.name
  plan_id      = aws_backup_plan.this.id
  iam_role_arn = aws_iam_role.backup.arn

  resources = concat(
    module.mongodb.data_ebs_volume_arns, 
    [module.datarobot_infra.postgres_db_instance_arn]
  )
}
