variable "subject_common_name" {
  description = "Fully qualified domain name (FQDN) associated with the certificate subject. Must be less than or equal to 64 characters in length."
  type        = string
}

variable "tags" {
  description = "default tags"
  type        = map(string)
}
