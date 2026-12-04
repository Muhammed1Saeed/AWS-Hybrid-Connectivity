resource "aws_ec2_transit_gateway" "Trasit-GW" {
  description = "This is our Transit Gatway"
}
resource "aws_ec2_transit_gateway_route" "default_to_hub" {
  destination_cidr_block         = "0.0.0.0/0"
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.hub.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway.Trasit-GW.association_default_route_table_id
}
