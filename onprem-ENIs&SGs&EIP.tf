# 1. Look up your existing Elastic IP in eu-north-1
data "aws_eip" "existing_fgt_eip" {
  provider  = aws.onprem
  public_ip = "13.62.124.236"
}

# 2. Security Groups (Created explicitly before ENIs)
resource "aws_security_group" "fgt_wan_sg" {
  provider    = aws.onprem
  name        = "FGT-WAN-SG"
  description = "Allow IPsec VPN and Admin access to FortiGate port1"
  vpc_id      = aws_vpc.on-prem.id

  ingress {
    description = "IPsec IKE"
    from_port   = 500
    to_port     = 500
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "IPsec NAT-T"
    from_port   = 4500
    to_port     = 4500
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "FortiGate HTTPS GUI & SSH"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # Restrict to your_ip/32 if desired
  }

  ingress {
    description = "FortiGate SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # Restrict to your_ip/32 if desired
  }
  
  ingress {
    description = "DNAT SSH to On-Premises LAN Server"
    from_port   = 2222
    to_port     = 2222
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "fgt_lan_sg" {
  provider    = aws.onprem
  name        = "FGT-LAN-SG"
  description = "Allow internal On-Prem and AWS VPC traffic on FortiGate port2"
  vpc_id      = aws_vpc.on-prem.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["192.168.0.0/16", "10.0.0.0/16", "10.10.0.0/16"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# 3. WAN & LAN Network Interfaces
resource "aws_network_interface" "fgt_wan_port1" {
  provider          = aws.onprem
  subnet_id         = aws_subnet.on-prem-WAN.id # 192.168.1.0/24
  private_ips       = ["192.168.1.10"]
  security_groups   = [aws_security_group.fgt_wan_sg.id]
  source_dest_check = false

  tags = { Name = "FGT-port1-WAN" }
}

resource "aws_network_interface" "fgt_lan_port2" {
  provider          = aws.onprem
  subnet_id         = aws_subnet.on-prem-LAN.id # 192.168.2.0/24
  private_ips       = ["192.168.2.10"]
  security_groups   = [aws_security_group.fgt_lan_sg.id]
  source_dest_check = false

  tags = { Name = "FGT-port2-LAN" }
}

# 4. Associate Existing EIP (13.62.124.236) to port1
resource "aws_eip_association" "fgt_eip_assoc" {
  provider             = aws.onprem
  allocation_id        = data.aws_eip.existing_fgt_eip.id
  network_interface_id = aws_network_interface.fgt_wan_port1.id
}
