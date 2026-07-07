variable "name" { type = string }
variable "alert_email" {
  type    = string
  default = ""
}
variable "ecs_cluster_name" { type = string }
variable "ecs_service_name" { type = string }
variable "alb_arn_suffix" { type = string }
variable "target_group_arn_suffix" { type = string }
variable "db_identifier" { type = string }
variable "waf_resource_arn" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
