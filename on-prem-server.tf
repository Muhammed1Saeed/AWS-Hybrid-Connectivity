variable "onprem_server_key_name" {
  description = "Name of the existing EC2 Key Pair used for the On-Premises server in eu-north-1"
  type        = string
  default     = "my-key-pair"
}

data "aws_ami" "al2023_onprem" {
  provider    = aws.onprem
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

data "aws_key_pair" "onprem_server" {
  provider = aws.onprem
  key_name = var.onprem_server_key_name
}

resource "aws_security_group" "onprem_lan_server_sg" {
  provider    = aws.onprem
  name        = "OnPrem-LAN-Server-SG"
  description = "Allow SSH and ICMP from On-Premises, FortiGate DNAT, and AWS VPCs"
  vpc_id      = aws_vpc.on-prem.id

  ingress {
    description = "SSH from On-Premises and AWS VPCs"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["192.168.0.0/16", "10.0.0.0/16", "10.10.0.0/16"]
  }

  ingress {
    description = "ICMP Ping from On-Premises and AWS VPCs"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = ["192.168.0.0/16", "10.0.0.0/16", "10.10.0.0/16"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "OnPrem-LAN-Server-SG" }
}

resource "aws_instance" "onprem_lan_server" {
  provider               = aws.onprem
  ami                    = data.aws_ami.al2023_onprem.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.on-prem-LAN.id
  private_ip             = "192.168.2.20"
  vpc_security_group_ids = [aws_security_group.onprem_lan_server_sg.id]
  key_name               = data.aws_key_pair.onprem_server.key_name

  tags = { Name = "OnPrem-LAN-Server" }
}