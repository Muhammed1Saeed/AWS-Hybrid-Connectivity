########################################################
# 1. Security Groups (App Tier & RDS Tier)
########################################################

# Security Group for Application EC2 Instances
resource "aws_security_group" "app_sg" {
  name        = "spoke1-app-sg"
  description = "Allow HTTP from Hub ALB, SSH and ICMP from Hub and On-Prem VPCs"
  vpc_id      = aws_vpc.spoke1.id

  # Allow inbound HTTP traffic from Hub VPC (Internal ALB)
  ingress {
    description = "HTTP from Hub VPC (ALB)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.hub.cidr_block]
  }

  # Allow inbound SSH traffic from Hub and On-Premises VPCs
  ingress {
    description = "SSH from Hub and On-Premises VPCs"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.hub.cidr_block, aws_vpc.on-prem.cidr_block]
  }

  # Allow inbound ICMP (Ping) traffic from Hub and On-Premises VPCs
  ingress {
    description = "ICMP from Hub and On-Premises VPCs"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [aws_vpc.hub.cidr_block, aws_vpc.on-prem.cidr_block]
  }

  # Allow all outbound traffic for updates and DB connectivity
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "spoke1-app-sg"
  }
}

# Security Group for RDS MySQL Database
resource "aws_security_group" "db_sg" {
  name        = "spoke1-db-sg"
  description = "Allow MySQL traffic ONLY from App EC2 Security Group"
  vpc_id      = aws_vpc.spoke1.id

  # Restrict MySQL access strictly to App Tier instances
  ingress {
    description     = "MySQL from App Tier"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.app_sg.id]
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

resource "aws_iam_instance_profile" "app_profile" {
  name = "spoke1-app-ec2-profile"
  role = aws_iam_role.app_ssm_role.name
}