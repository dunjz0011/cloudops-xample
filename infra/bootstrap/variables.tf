variable "aws_region" {
  description = "AWS region for Terraform state resources."
  type        = string
  default     = "ap-southeast-1"
}

variable "project_name" {
  description = "Project name used in backend resource names."
  type        = string
  default     = "cloudops-learning"
}
