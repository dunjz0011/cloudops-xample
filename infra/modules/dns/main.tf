resource "aws_route53_record" "api" {
  count   = var.create_route53_records && var.api_domain_name != "" ? 1 : 0
  zone_id = var.hosted_zone_id
  name    = var.api_domain_name
  type    = "CNAME"
  ttl     = 300
  records = [var.alb_dns_name]
}

resource "aws_route53_record" "frontend" {
  count   = var.create_route53_records && var.frontend_domain_name != "" ? 1 : 0
  zone_id = var.hosted_zone_id
  name    = var.frontend_domain_name
  type    = "CNAME"
  ttl     = 300
  records = [var.cloudfront_domain_name]
}
