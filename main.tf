terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

provider "aws" {
  region = var.region
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

resource "aws_security_group" "secure_sg" {
  name        = "${var.project_prefix}-secure-sg"
  description = "SG con puertos restringidos"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "HTTP from specific IPs"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  egress {
    description = "HTTPS outbound"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTP outbound for updates"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "${var.project_prefix}-secure-sg"
    Environment = var.environment
    Project     = var.project_prefix
    Security    = "Restricted"
  }
}

resource "aws_s3_bucket" "demo_bucket" {
  bucket = "${var.project_prefix}-demo-${random_id.suffix.hex}"

  tags = {
    Name        = "${var.project_prefix}-demo-bucket"
    Environment = var.environment
    Project     = var.project_prefix
    Security    = "Private"
  }
}

resource "aws_s3_bucket_ownership_controls" "demo_bucket_ownership" {
  bucket = aws_s3_bucket.demo_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_public_access_block" "demo_bucket_pab" {
  bucket                  = aws_s3_bucket.demo_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "demo_bucket_encryption" {
  bucket = aws_s3_bucket.demo_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "demo_bucket_versioning" {
  bucket = aws_s3_bucket.demo_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

data "aws_iam_policy_document" "secure_limited_access" {
  statement {
    sid    = "S3ReadAccess"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:ListBucket"
    ]
    resources = [
      aws_s3_bucket.demo_bucket.arn,
      "${aws_s3_bucket.demo_bucket.arn}/*"
    ]
  }

  statement {
    sid    = "EC2ReadAccess"
    effect = "Allow"
    actions = [
      "ec2:DescribeInstances",
      "ec2:DescribeSecurityGroups"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_user" "demo_user" {
  name = "${var.project_prefix}-user"

  tags = {
    Name        = "${var.project_prefix}-user"
    Environment = var.environment
    Project     = var.project_prefix
  }
}

resource "aws_iam_policy" "secure_policy" {
  name        = "${var.project_prefix}-secure-policy"
  description = "Policy with limited permissions following least privilege principle"
  policy      = data.aws_iam_policy_document.secure_limited_access.json

  tags = {
    Name        = "${var.project_prefix}-secure-policy"
    Environment = var.environment
    Project     = var.project_prefix
  }
}

resource "aws_iam_user_policy_attachment" "attach_secure" {
  user       = aws_iam_user.demo_user.name
  policy_arn = aws_iam_policy.secure_policy.arn
}

data "aws_ami" "al2" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

resource "aws_instance" "web" {
  ami           = data.aws_ami.al2.id
  instance_type = "t2.micro"
  subnet_id     = element(data.aws_subnets.default.ids, 0)

  vpc_security_group_ids      = [aws_security_group.secure_sg.id]
  associate_public_ip_address = true

  user_data = <<-EOT
              #!/bin/bash
              yum update -y
              yum install -y httpd
              echo "<h1>Servidor Seguro</h1>" > /var/www/html/index.html
              systemctl enable httpd
              systemctl start httpd
              EOT

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = {
    Name        = "${var.project_prefix}-web-server"
    Environment = var.environment
    Project     = var.project_prefix
    Security    = "Hardened"
  }
}

resource "random_id" "suffix" {
  byte_length = 2
}
