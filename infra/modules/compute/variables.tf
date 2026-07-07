variable "name" { type = string }
variable "vpc_id" { type = string }
variable "public_subnet_ids" { type = list(string) }
variable "private_subnet_ids" { type = list(string) }
variable "alb_security_group_id" { type = string }
variable "ecs_security_group_id" { type = string }
variable "db_secret_arn" { type = string }
variable "db_host" { type = string }
variable "db_name" { type = string }
variable "certificate_arn" {
  type    = string
  default = ""
}
variable "container_port" {
  type    = number
  default = 8000
}
variable "desired_count" {
  type    = number
  default = 1
}
variable "cpu" {
  type    = number
  default = 256
}
variable "memory" {
  type    = number
  default = 512
}
variable "image_tag" {
  type    = string
  default = "latest"
}
variable "tags" {
  type    = map(string)
  default = {}
}
