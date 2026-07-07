variable "aws_region" {
  type    = string
  default = "ap-southeast-1"
}
variable "project_name" {
  type    = string
  default = "cloudops-learning"
}
variable "environment" {
  type    = string
  default = "staging"
}
variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}
variable "domain_name" {
  type    = string
  default = ""
}
variable "api_subdomain" {
  type    = string
  default = "api-staging"
}
variable "frontend_subdomain" {
  type    = string
  default = "app-staging"
}
variable "create_route53_records" {
  type    = bool
  default = false
}
variable "hosted_zone_id" {
  type    = string
  default = ""
}
variable "alb_certificate_arn" {
  type    = string
  default = ""
}
variable "cloudfront_certificate_arn" {
  type    = string
  default = ""
}
variable "alert_email" {
  type    = string
  default = ""
}
variable "enable_bastion" {
  type    = bool
  default = false
}
variable "enable_nat_gateway" {
  type    = bool
  default = true
}
