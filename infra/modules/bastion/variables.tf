variable "name" { type = string }
variable "enable_bastion" {
  type    = bool
  default = false
}
variable "subnet_id" { type = string }
variable "security_group_id" { type = string }
variable "instance_type" {
  type    = string
  default = "t4g.nano"
}
variable "tags" {
  type    = map(string)
  default = {}
}
