output "bastion_instance_id" {
  value = try(aws_instance.this[0].id, null)
}
