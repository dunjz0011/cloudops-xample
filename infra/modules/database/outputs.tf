output "db_instance_address" { value = aws_db_instance.this.address }
output "db_instance_identifier" { value = aws_db_instance.this.identifier }
output "db_instance_port" { value = aws_db_instance.this.port }
output "db_name" { value = var.db_name }
output "db_secret_arn" { value = aws_secretsmanager_secret.db.arn }
