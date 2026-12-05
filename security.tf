########################################################
# 1. Security Groups (ASG App Tier & RDS Tier)
########################################################

# Security Group for RDS MySQL Database
resource "aws_security_group" "db_sg" {
  name        = "spoke1-db-sg"
  description = "Allow MySQL traffic only from the ASG application instances"
  vpc_id      = aws_vpc.spoke1.id

  ingress {
    description     = "MySQL from ASG application instances"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.asg_app_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "spoke1-db-sg"
  }
}

########################################################
# 2. IAM Role for AWS Systems Manager (Session Manager)
########################################################

resource "aws_iam_role" "app_ssm_role" {
  name = "spoke1-app-ec2-ssm-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "spoke1-app-ec2-ssm-role"
  }
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.app_ssm_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "app_s3_deploy" {
  name = "spoke1-app-s3-deploy-policy"
  role = aws_iam_role.app_ssm_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = "${aws_s3_bucket.cybershield_deploy.arn}/${local.cybershield_bundle_key}"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "app_profile" {
  name = "spoke1-app-ec2-profile"
  role = aws_iam_role.app_ssm_role.name
}