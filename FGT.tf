# 3. FortiGate EC2 Instance with automatic user_data bootstrap
variable "fortigate_key_name" {
  description = "Name of the existing EC2 Key Pair used for FortiGate in eu-north-1"
  type        = string
  default     = "FGT-key-pair"
}

data "aws_key_pair" "fortigate" {
  provider = aws.onprem
  key_name = var.fortigate_key_name
}

resource "aws_instance" "fortigate" {
  provider      = aws.onprem
  ami           = "ami-05227024e16445ed0" # FortiGate 8.0.2 AMI in eu-north-1
  instance_type = "t3.small"
  key_name      = data.aws_key_pair.fortigate.key_name

  cpu_options {
    core_count       = 1
    threads_per_core = 1
  }

  network_interface {
    network_interface_id = aws_network_interface.fgt_wan_port1.id
    device_index         = 0
  }

  network_interface {
    network_interface_id = aws_network_interface.fgt_lan_port2.id
    device_index         = 1
  }

  user_data = replace(templatefile("${path.module}/fgt-bootstrap.tftpl", {
    tunnel1_address       = aws_vpn_connection.hybrid_vpn.tunnel1_address
    tunnel1_psk           = aws_vpn_connection.hybrid_vpn.tunnel1_preshared_key
    tunnel1_cgw_inside_ip = aws_vpn_connection.hybrid_vpn.tunnel1_cgw_inside_address
    tunnel1_vgw_inside_ip = aws_vpn_connection.hybrid_vpn.tunnel1_vgw_inside_address

    tunnel2_address       = aws_vpn_connection.hybrid_vpn.tunnel2_address
    tunnel2_psk           = aws_vpn_connection.hybrid_vpn.tunnel2_preshared_key
    tunnel2_cgw_inside_ip = aws_vpn_connection.hybrid_vpn.tunnel2_cgw_inside_address
    tunnel2_vgw_inside_ip = aws_vpn_connection.hybrid_vpn.tunnel2_vgw_inside_address
  }), "\r\n", "\n")

  tags = { Name = "OnPrem-FortiGate-VPN" }
}