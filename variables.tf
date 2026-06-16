variable "name" {
  description = "Unique name of the STS tenant"
  type        = string
}

variable "account" {
  description = "ID of the STS AWS account"
  type        = string
}

variable "environment" {
  description = "STS environment type (dev, stg, prd)"
  type        = string

  validation {
    condition     = contains(["dev", "stg", "prd"], var.environment)
    error_message = "Environment can only be one of the following: dev, stg or prd."
  }
}

variable "vpc_cidr" {
  description = "The IPv4 CIDR block for the VPC"
  type        = string
}

variable "eks_admin_role_name" {
  description = "Name of IAM role to create a ClusterAdmin access entry for"
  type        = string
  default     = null
}

variable "vpc_peering_connections" {
  description = "Map of VPC peering connections to accept and create routes for"
  type = map(object({
    id   = string
    cidr = string
  }))
  default = {}
}

variable "datarobot_license" {
  description = "License for the DataRobot application"
  type        = string
}