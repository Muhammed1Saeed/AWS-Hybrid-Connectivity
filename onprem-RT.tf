# 1. Public WAN Route Table (for 192.168.1.0/24 where FortiGate port1 + EIP sit)
resource "aws_route_table" "onprem_wan_rt" {
  provider = aws.onprem
  vpc_id   = aws_vpc.on-prem.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.on-prem-igw.id
  }

  tags = {
    Name = "OnPrem-WAN-Public-RT"
  }
}

resource "aws_route_table_association" "onprem_wan_assoc" {
  provider       = aws.onprem
  subnet_id      = aws_subnet.on-prem-WAN.id # 192.168.1.0/24
  route_table_id = aws_route_table.onprem_wan_rt.id
}

# 2. Private LAN Route Table (for 192.168.2.0/24 where On-Prem App EC2 & FortiGate port2 sit)
resource "aws_route_table" "onprem_private_rt" {
  provider = aws.onprem
  vpc_id   = aws_vpc.on-prem.id

  route {
    cidr_block           = "10.0.0.0/16"
    network_interface_id = aws_network_interface.fgt_lan_port2.id
  }

  route {
    cidr_block           = "10.10.0.0/16"
    network_interface_id = aws_network_interface.fgt_lan_port2.id
  }

  route {
    cidr_block           = "0.0.0.0/0"
    network_interface_id = aws_network_interface.fgt_lan_port2.id
  }

  tags = {
    Name = "OnPrem-Private-LAN-RT"
  }
}

resource "aws_route_table_association" "onprem_private_assoc" {
  provider       = aws.onprem
  subnet_id      = aws_subnet.on-prem-LAN.id # 192.168.2.0/24
  route_table_id = aws_route_table.onprem_private_rt.id
}