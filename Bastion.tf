########################################################
# Bastion Host (Jump Server) in the Hub public subnet
# Used to SSH into the private application servers.
# The key pair is created manually in the AWS Console.
########################################################

variable "bastion_key_name" {
  description = "Name of the existing EC2 Key Pair used for the Bastion"
  type        = string
  default     = "another-key"
}

data "aws_key_pair" "bastion" {
  key_name = var.bastion_key_name
}

############################
# AMI: latest Amazon Linux 2023
############################
data "aws_ami" "bastion_ami" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

############################
# Security Group: SSH from anywhere, all outbound
############################
resource "aws_security_group" "bastion" {
  name        = "hub-bastion-sg"
  description = "Bastion host SSH access"
  vpc_id      = aws_vpc.hub.id

  ingress {
    description = "SSH from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "ICMP (ping) from On-Prem"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = ["192.168.0.0/16"]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "hub-bastion-sg"
  }
}

############################
# Bastion EC2 instance (hub-pub-a, public IP)
############################
resource "aws_instance" "bastion" {
  ami                         = data.aws_ami.bastion_ami.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.hub-pub-a.id
  vpc_security_group_ids      = [aws_security_group.bastion.id]
  key_name                    = data.aws_key_pair.bastion.key_name
  associate_public_ip_address = true

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "hub-bastion"
  }
}

############################
# Output
############################
output "bastion_public_ip" {
  description = "Public IP of the Bastion host"
  value       = aws_instance.bastion.public_ip
}
