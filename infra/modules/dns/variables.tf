variable "create_route53_records" {
  description = "Whether to create Route53 records. Keep false when DNS is managed by Cloudflare."
  type        = bool
  default     = false
}
variable "hosted_zone_id" {
  type    = string
  default = ""
}
variable "api_domain_name" {
  type    = string
  default = ""
}
variable "frontend_domain_name" {
  type    = string
  default = ""
}
variable "alb_dns_name" { type = string }
variable "cloudfront_domain_name" { type = string }
