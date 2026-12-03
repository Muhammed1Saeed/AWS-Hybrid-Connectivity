# Security group for the Interface Endpoints
resource "aws_security_group" "endpoint_sg" {
  name        = "spoke1-endpoint-sg"
  description = "Allow HTTPS to the VPC endpoints"
  vpc_id      = aws_vpc.spoke1.id

  ingress {
    description = "HTTPS from Spoke 1"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.10.0.0/16"]
  }

  tags = {
    Name = "spoke1-endpoint-sg"
  }
}

# The 5 Interface Endpoints
locals {
  interface_endpoints = [
    "ssm",
    "ssmmessages",
    "ec2messages",
    "secretsmanager",
    "logs",
  ]
}

resource "aws_vpc_endpoint" "interface" {
  for_each = toset(local.interface_endpoints)

  vpc_id              = aws_vpc.spoke1.id
  service_name        = "com.amazonaws.us-east-1.${each.value}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.spoke1-endpoint-a.id, aws_subnet.spoke1-endpoint-b.id]
  security_group_ids  = [aws_security_group.endpoint_sg.id]
  private_dns_enabled = true

  tags = {
    Name = "spoke1-${each.value}-endpoint"
  }
}

# S3 Gateway Endpoint (free)
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.spoke1.id
  service_name      = "com.amazonaws.us-east-1.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.app.id, aws_route_table.app_db.id]

  tags = {
    Name = "spoke1-s3-endpoint"
  }
}
