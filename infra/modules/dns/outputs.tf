output "cloudflare_api_cname_target" { value = var.alb_dns_name }
output "cloudflare_frontend_cname_target" { value = var.cloudfront_domain_name }
