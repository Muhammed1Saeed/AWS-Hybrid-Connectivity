# Hub VPC Routing, TGW Attachment and Bastion - Documentation

Author: Mohammed Hussein

Scope: the Hub VPC attachment to the Transit Gateway, the three Hub route tables, and the Bastion host (jump server) in the Hub public subnet.
All of this work is in new files; no existing file was modified.

## 1. Files

| File | Content |
|---|---|
| `Hub_TGW_Attachment.tf` | Hub VPC attachment to the Transit Gateway |
| `Hub_Routing_Tables.tf` | 3 Hub route tables, their routes and subnet associations |
| `Bastion.tf` | Bastion EC2 instance, its security group and the public IP output |

## 2. Hub VPC subnets (10.0.0.0/16)

| Subnet | CIDR | AZ | Purpose |
|---|---|---|---|
| hub-pub-a | 10.0.1.0/24 | us-east-1a | NAT Gateway, Bastion |
| hub-pvt-ALB-a | 10.0.2.0/24 | us-east-1a | Internal ALB |
| hub-pvt-ALB-b | 10.0.3.0/24 | us-east-1b | Internal ALB |
| hub-pvt-TGW-a | 10.0.4.0/24 | us-east-1a | TGW attachment |
| hub-pvt-TGW-b | 10.0.5.0/24 | us-east-1b | TGW attachment |

## 3. Transit Gateway attachment

`aws_ec2_transit_gateway_vpc_attachment.hub` connects the Hub VPC to the Transit Gateway (`aws_ec2_transit_gateway.Trasit-GW`) using the two Hub TGW subnets, one in each Availability Zone (10.0.4.0/24 and 10.0.5.0/24).
A TGW attachment needs one subnet per AZ, which is why the Hub subnets must be in different zones.

## 4. Hub route tables

| Route table | Associated subnets | Destination | Target |
|---|---|---|---|
| hub-public-rt | hub-pub-a (10.0.1.0/24) | 0.0.0.0/0 | Internet Gateway |
| | | 10.10.0.0/16 (Spoke1) | Transit Gateway |
| | | 192.168.0.0/16 (On-Prem) | Transit Gateway |
| hub-alb-rt | hub-pvt-ALB-a, hub-pvt-ALB-b (10.0.2.0/24, 10.0.3.0/24) | 10.10.0.0/16 (Spoke1) | Transit Gateway |
| | | 192.168.0.0/16 (On-Prem) | Transit Gateway |
| | | 0.0.0.0/0 | NAT Gateway |
| hub-tgw-rt | hub-pvt-TGW-a, hub-pvt-TGW-b (10.0.4.0/24, 10.0.5.0/24) | 0.0.0.0/0 | NAT Gateway |

The routes that point to the Transit Gateway depend on the Hub attachment (`depends_on`), because AWS rejects a TGW route for a VPC that is not attached yet.

### How traffic flows

- **Internet access from the Spoke:** the Spoke has no IGW and no NAT. Its traffic reaches the Hub through the TGW and lands in the Hub TGW subnets. `hub-tgw-rt` sends it to the NAT Gateway in `hub-pub-a`, and the NAT sends it out through the Internet Gateway.
- **Return traffic:** `hub-public-rt` has routes back to 10.10.0.0/16 and 192.168.0.0/16 through the TGW, so replies from the NAT reach the Spoke and On-Prem networks.
- **Hub to Spoke and On-Prem:** the ALB subnets and the public subnet reach 10.10.0.0/16 and 192.168.0.0/16 through the TGW.

## 5. Bastion host (jump server)

The Bastion is an EC2 instance in the public subnet `hub-pub-a` with a public IP. It is the entry point used to reach the private application servers over SSH.

| Item | Value |
|---|---|
| Instance | `hub-bastion`, t3.micro, Amazon Linux 2023 |
| Subnet | hub-pub-a (10.0.1.0/24) |
| Key pair | `core1-key` (created manually in the AWS Console, us-east-1) |
| Metadata | IMDSv2 required |
| Output | `bastion_public_ip` |

### Security group `hub-bastion-sg`

| Direction | Protocol / Port | Source or destination | Purpose |
|---|---|---|---|
| Inbound | TCP 22 | 0.0.0.0/0 | SSH from anywhere (as requested) |
| Inbound | ICMP | 192.168.0.0/16 | Ping from the On-Prem VMs |
| Outbound | All | 0.0.0.0/0 | Reach the private servers and the internet |

### Using the Bastion

1. Connect to the Bastion with the public IP from the Terraform output:
   `ssh -i core1-key.pem ec2-user@<bastion_public_ip>`
2. From the Bastion, connect to a private server by its private IP.
   The security group of the application servers must allow TCP 22 from 10.0.1.0/24 (the Bastion subnet).

## 6. Connectivity tests (after apply)

| # | Test | Expected |
|---|---|---|
| 1 | Hub attachment state in the console (VPC, Transit Gateway Attachments) | `available` |
| 2 | `ssh -i core1-key.pem ec2-user@<bastion_public_ip>` | Login succeeds |
| 3 | From an On-Prem VM: `ping <bastion_private_ip>` | Replies received (needs the VPN to be up) |
| 4 | From the Bastion: `ssh ec2-user@<app_server_private_ip>` | Login succeeds (needs the app security group rule) |
| 5 | From an app server: `curl -I https://github.com` | Response received, through the TGW and the Hub NAT |

## 7. Notes

1. The Bastion allows SSH from anywhere because it was requested. It can be restricted to a single IP later by changing the CIDR in the security group.
2. The Bastion public IP changes if the instance is stopped and started. An Elastic IP can be added to keep it fixed.
3. The private key `core1-key.pem` is shared with the team privately and is never committed to the repository.
4. The ping test from On-Prem depends on the VPN and the On-Prem routing, which belong to another team member.
