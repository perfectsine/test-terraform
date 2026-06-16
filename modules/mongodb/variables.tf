variable "name" {
  description = "Prefix to apply to created resources"
  type        = string
}

variable "account" {
  description = "STS account ID"
  type        = string
}

variable "partition" {
  description = "AWS partition"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
}

variable "azs" {
  description = "Names of availability zones to deploy resources into"
  type        = list(string)
}

variable "subnets" {
  description = "Subnet IDs to place mongodb EC2 instances into"
  type        = list(string)
}

variable "dns_zone_id" {
  description = "Public DNS Route53 zone ID"
  type        = string
}

variable "domain_name" {
  description = "Name of the hosted zone domain used for mongodb hosts"
  type        = string
}

variable "private_ca_arn" {
  description = "ARN of the ACM Private Certificate Authority used to sign mongodb instance certificates"
  type        = string
}

variable "instance_ami" {
  description = "AMI ID to use for mongodb EC2 instances"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for mongo"
  type        = string
  default     = "t3.xlarge"
}

variable "instance_count" {
  description = "Number of mongo instances"
  type        = number
  default     = 3
}

variable "kms_key_id" {
  description = "ID of the KMS key to use for EBS volume encryption"
  type        = string
  default     = null
}

variable "data_disk_size" {
  description = "Size of the MongoDB data partition"
  type        = number
  default     = 50
}

variable "scanner_cidr" {
  description = "IP of the nexpose scanner in CIDR notation"
  type        = string
}

variable "additional_ec2_user_data" {
  description = "Additional user_data to pass to EC2 instance in addition to mongod setup"
  type        = string
  default     = ""
}

variable "tags" {
  description = "tags"
  type        = map(any)
}
