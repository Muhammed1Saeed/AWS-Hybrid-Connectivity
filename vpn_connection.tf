data "aws_customer_gateway" "existing_cgw" {
  filter {
    name   = "ip-address"
    values = ["13.62.124.236"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

resource "aws_vpn_connection" "hybrid_vpn" {
  customer_gateway_id = data.aws_customer_gateway.existing_cgw.id
  transit_gateway_id  = aws_ec2_transit_gateway.Trasit-GW.id
  type                = "ipsec.1"
  static_routes_only  = false

  tags = { Name = "Hybrid-S2S-VPN" }
}