provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.tags
  }
}

locals {
  name = "${var.project_name}-${var.environment}"
  tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
  api_domain      = var.domain_name == "" ? "" : "${var.api_subdomain}.${var.domain_name}"
  frontend_domain = var.domain_name == "" ? "" : "${var.frontend_subdomain}.${var.domain_name}"
}

module "network" {
  source             = "../../modules/network"
  name               = local.name
  vpc_cidr           = var.vpc_cidr
  enable_nat_gateway = var.enable_nat_gateway
  tags               = local.tags
}

module "security" {
  source = "../../modules/security"
  name   = local.name
  vpc_id = module.network.vpc_id
  tags   = local.tags
}

module "database" {
  source                = "../../modules/database"
  name                  = local.name
  database_subnet_ids   = module.network.database_subnet_ids
  rds_security_group_id = module.security.rds_security_group_id
  tags                  = local.tags
}

module "compute" {
  source                = "../../modules/compute"
  name                  = local.name
  vpc_id                = module.network.vpc_id
  public_subnet_ids     = module.network.public_subnet_ids
  private_subnet_ids    = module.network.private_subnet_ids
  alb_security_group_id = module.security.alb_security_group_id
  ecs_security_group_id = module.security.ecs_security_group_id
  db_secret_arn         = module.database.db_secret_arn
  db_host               = module.database.db_instance_address
  db_name               = module.database.db_name
  certificate_arn       = var.alb_certificate_arn
  image_tag             = var.environment
  tags                  = local.tags
}

module "frontend" {
  source          = "../../modules/frontend"
  name            = local.name
  certificate_arn = var.cloudfront_certificate_arn
  aliases         = local.frontend_domain == "" ? [] : [local.frontend_domain]
  tags            = local.tags
}

module "dns" {
  source                 = "../../modules/dns"
  create_route53_records = var.create_route53_records
  hosted_zone_id         = var.hosted_zone_id
  api_domain_name        = local.api_domain
  frontend_domain_name   = local.frontend_domain
  alb_dns_name           = module.compute.alb_dns_name
  cloudfront_domain_name = module.frontend.cloudfront_domain_name
}

module "bastion" {
  source            = "../../modules/bastion"
  name              = local.name
  enable_bastion    = var.enable_bastion
  subnet_id         = module.network.private_subnet_ids[0]
  security_group_id = module.security.bastion_security_group_id
  tags              = local.tags
}

module "observability" {
  source                  = "../../modules/observability"
  name                    = local.name
  alert_email             = var.alert_email
  ecs_cluster_name        = module.compute.ecs_cluster_name
  ecs_service_name        = module.compute.ecs_service_name
  alb_arn_suffix          = module.compute.alb_arn_suffix
  target_group_arn_suffix = module.compute.target_group_arn_suffix
  db_identifier           = module.database.db_instance_identifier
  waf_resource_arn        = module.compute.alb_arn
  tags                    = local.tags
}
