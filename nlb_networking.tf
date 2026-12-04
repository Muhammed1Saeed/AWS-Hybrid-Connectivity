########################################################
# Dedicated Internal NLB Subnets - Spoke 1
########################################################

resource "aws_subnet" "spoke1-nlb-a" {
  vpc_id                  = aws_vpc.spoke1.id
  cidr_block              = "10.10.9.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = false

  tags = {
    Name = "spoke1-nlb-a"
  }
}

resource "aws_subnet" "spoke1-nlb-b" {
  vpc_id                  = aws_vpc.spoke1.id
  cidr_block              = "10.10.10.0/24"
  availability_zone       = "us-east-1b"
  map_public_ip_on_launch = false

  tags = {
    Name = "spoke1-nlb-b"
  }
}
########################################################
# Dedicated NLB Route Table
########################################################

resource "aws_route_table" "spoke1_nlb" {
  vpc_id = aws_vpc.spoke1.id

  tags = {
    Name = "spoke1-nlb-rt"
  }
}

resource "aws_route" "spoke1_nlb_to_hub" {
  route_table_id         = aws_route_table.spoke1_nlb.id
  destination_cidr_block = "10.0.0.0/16"
  transit_gateway_id     = aws_ec2_transit_gateway.Trasit-GW.id

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.app
  ]
}

resource "aws_route_table_association" "spoke1_nlb_a" {
  subnet_id      = aws_subnet.spoke1-nlb-a.id
  route_table_id = aws_route_table.spoke1_nlb.id
}

resource "aws_route_table_association" "spoke1_nlb_b" {
  subnet_id      = aws_subnet.spoke1-nlb-b.id
  route_table_id = aws_route_table.spoke1_nlb.id
}
########################################################
# Security Group for Internal NLB
########################################################

resource "aws_security_group" "spoke1_nlb_sg" {
  name        = "spoke1-internal-nlb-sg"
  description = "Allow HTTP traffic from Hub VPC to Internal NLB"
  vpc_id      = aws_vpc.spoke1.id

  ingress {
    description = "HTTP from Hub VPC"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.hub.cidr_block]
  }

  egress {
    description = "Allow outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "spoke1-internal-nlb-sg"
  }
}
