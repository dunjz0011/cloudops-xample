data "aws_ami" "al2023_arm" {
  count       = var.enable_bastion ? 1 : 0
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-arm64"]
  }
}

resource "aws_iam_role" "ssm" {
  count = var.enable_bastion ? 1 : 0
  name  = "${var.name}-ssm-bastion-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "ssm" {
  count      = var.enable_bastion ? 1 : 0
  role       = aws_iam_role.ssm[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm" {
  count = var.enable_bastion ? 1 : 0
  name  = "${var.name}-ssm-bastion-profile"
  role  = aws_iam_role.ssm[0].name
}

resource "aws_instance" "this" {
  count                       = var.enable_bastion ? 1 : 0
  ami                         = data.aws_ami.al2023_arm[0].id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  iam_instance_profile        = aws_iam_instance_profile.ssm[0].name
  associate_public_ip_address = false

  tags = merge(var.tags, { Name = "${var.name}-ssm-bastion" })
}
