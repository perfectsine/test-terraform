################################################################################
# core-credentials
################################################################################

resource "random_password" "asymmetric_key" {
  length      = 32
  special     = false
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
}

resource "random_password" "drsecure_key" {
  length      = 32
  special     = false
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
}

resource "aws_secretsmanager_secret" "core_credentials" {
  name                    = "/sts/${var.name}/core-credentials"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "core_credentials" {
  secret_id     = aws_secretsmanager_secret.core_credentials.id
  secret_string = jsonencode({
    asymmetrickey = "aeshex256:${random_password.asymmetric_key.result}"
    drsecurekey   = "aeshex256:${random_password.drsecure_key.result}"
  })
}


################################################################################
# PostgreSQL
################################################################################

locals {
  postgresql_dbs = toset([
    "modmon",
    "cspspark",
    "computejobs",
    "buildservice",
    "messagequeue",
    "predenv",
    "sushihydra",
    "identityresourceservice",
    "entitlement",
    "oauthproviders"
  ])
}

resource "random_password" "pcs_db" {
  for_each = local.postgresql_dbs

  length      = 32
  special     = false
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
}

resource "aws_secretsmanager_secret" "pcs_db" {
  for_each = local.postgresql_dbs

  name                    = "/sts/${var.name}/pcs-db-${each.value}"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "pcs_db" {
  for_each = local.postgresql_dbs

  secret_id     = aws_secretsmanager_secret.pcs_db[each.value].id
  secret_string = jsonencode({
    username = each.value
    password = random_password.pcs_db[each.value].result
    database = each.value
  })
}

resource "aws_secretsmanager_secret" "pcs_postgresql_initdb" {
  name                    = "/sts/${var.name}/pcs-postgresql-initdb"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "pcs_postgresql_initdb" {
  secret_id = aws_secretsmanager_secret.pcs_postgresql_initdb.id
  secret_string = jsonencode({for db in local.postgresql_dbs : "${db}.sql" => templatefile("${path.module}/templates/pcs_postgresql_initdb.tftpl", {
    username = db
    password = random_password.pcs_db[db].result
    database = db
  })})
}

resource "random_password" "dr_postgres" {
  length      = 32
  special     = false
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
}

resource "aws_secretsmanager_secret" "pcs_postgresql" {
  name                    = "/sts/${var.name}/pcs-postgresql"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "pcs_postgresql" {
  secret_id     = aws_secretsmanager_secret.pcs_postgresql.id
  secret_string = jsonencode({
    database          = "datarobot"
    username          = "datarobot"
    password          = random_password.dr_postgres.result
    postgres-username = "postgres"
    postgres-password = module.datarobot_infra.postgres_password
    repmgr-username   = "repmgr"
    repmgr-password   = module.datarobot_infra.postgres_password
  })
}

provider "postgresql" {
  host      = module.datarobot_infra.postgres_endpoint
  username  = "postgres"
  password  = module.datarobot_infra.postgres_password
  superuser = false
}

resource "random_password" "postgresql_scan_user" {
  length      = 32
  special     = false
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
}

resource "postgresql_role" "scan_user" {
  name     = "scan_user"
  login    = true
  password = random_password.postgresql_scan_user.result
}

resource "postgresql_grant_role" "scan_user" {
  role       = postgresql_role.scan_user.name
  grant_role = "pg_read_all_settings"
}

resource "aws_secretsmanager_secret" "postgresql_scan_user" {
  name                    = "/sts/${var.name}/postgresql-scan-user"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "postgresql_scan_user" {
  secret_id     = aws_secretsmanager_secret.postgresql_scan_user.id
  secret_string = jsonencode({
    username = "scan_user"
    password = random_password.postgresql_scan_user.result
  })
}


################################################################################
# MongoDB
################################################################################

resource "aws_secretsmanager_secret" "mongodb_password" {
  name                    = "/sts/${var.name}/pcs-mongo"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "mongodb_password" {
  secret_id     = aws_secretsmanager_secret.mongodb_password.id
  secret_string = jsonencode({
    mongodb-root-username = "pcs-mongodb"
    mongodb-root-password = module.mongodb.password
  })
}


################################################################################
# Redis
################################################################################

resource "aws_secretsmanager_secret" "redis_password" {
  name                    = "/sts/${var.name}/pcs-redis"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "redis_password" {
  secret_id     = aws_secretsmanager_secret.redis_password.id
  secret_string = jsonencode({
    redis-password = module.datarobot_infra.redis_password
  })
}


################################################################################
# Elasticsearch
################################################################################

resource "random_password" "elasticsearch" {
  length      = 32
  special     = false
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
}

resource "aws_secretsmanager_secret" "elasticsearch_password" {
  name                    = "/sts/${var.name}/pcs-elasticsearch"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "elasticsearch_password" {
  secret_id     = aws_secretsmanager_secret.elasticsearch_password.id
  secret_string = jsonencode({
    elasticsearch-password = random_password.elasticsearch.result
  })
}


################################################################################
# Nexpose scan user
################################################################################

resource "random_password" "nexpose" {
  length           = 32
  min_lower        = 8
  min_upper        = 8
  min_numeric      = 8
  min_special      = 8
  override_special = "!#%*()-_=+[]:?" # avoid shell conflicts
}

resource "aws_secretsmanager_secret" "nexpose_user" {
  name                    = "/sts/${var.name}/nexpose-user"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "nexpose_user" {
  secret_id     = aws_secretsmanager_secret.nexpose_user.id
  secret_string = jsonencode({
    username = "svc-nexpose"
    password = random_password.nexpose.result
  })
}