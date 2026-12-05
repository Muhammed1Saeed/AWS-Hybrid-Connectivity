# 🌐 AWS Hybrid Cloud Connectivity & Cyber Shield Platform

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.10-623CE4?logo=terraform&logoColor=white)](https://www.terraform.io/)
[![AWS](https://img.shields.io/badge/AWS-Multi--Region%20%7C%20TGW%20%7C%20WAF%20%7C%20CloudFront-FF9900?logo=amazon-aws&logoColor=white)](https://aws.amazon.com/)
[![FortiGate](https://img.shields.io/badge/FortiGate-8.0.2%20IPsec%20%26%20BGP-EE3124?logo=fortinet&logoColor=white)](https://www.fortinet.com/)
[![Flask](https://img.shields.io/badge/App-Flask%20%7C%20Gunicorn-000000?logo=flask&logoColor=white)](https://flask.palletsprojects.com/)
[![MySQL](https://img.shields.io/badge/Database-RDS%20MySQL%208.0-4479A1?logo=mysql&logoColor=white)](https://aws.amazon.com/rds/mysql/)

> **🧭 Project focus:** Terraform-built, two-region hybrid networking, private application hosting, secure public delivery, and infrastructure-as-code operations.

---

## 📌 Project Overview

This project provisions a **multi-region AWS hybrid cloud lab**. A simulated on-premises data center in **`eu-north-1`** connects to an AWS **Hub-and-Spoke** environment in **`us-east-1`** through two **IPsec Site-to-Site VPN tunnels** with dynamic **eBGP** routing.

The AWS environment hosts the **Cyber Shield (منصة درع السايبر)** Flask application and MySQL database behind:

🛡️ **AWS WAF** • ☁️ **CloudFront VPC Origin** • ⚖️ **Internal ALB** • 🔀 **Internal NLB** • 📈 **Auto Scaling** • 🗄️ **Amazon RDS MySQL**

---

## 🏗️ End-to-End Architecture

```text
                              ┌───────────────────────┐
                              │    🌍 Internet Users   │
                              └───────────┬───────────┘
                                          │ HTTPS
                                          ▼
                              ┌───────────────────────┐
                              │  🛡️  AWS WAFv2        │
                              │  ☁️  CloudFront       │
                              └───────────┬───────────┘
                                          │ VPC Origin / HTTP 80
  ┌───────────────────────────────────────┼─────────────────────────────────────────┐
  │ AWS Cloud — us-east-1                 ▼                                         │
  │                                                                                │
  │  ┌─────────────────────────────┐      ┌────────────────────────────────────┐   │
  │  │ 🏢 HUB VPC                  │      │ 🧩 SPOKE 1 APP VPC                │   │
  │  │ 10.0.0.0/16                 │      │ 10.10.0.0/16                      │   │
  │  │                             │      │                                    │   │
  │  │ • Internal ALB              │      │ • Internal NLB                     │   │
  │  │   10.0.2.0/24 . 10.0.3.0/24 │      │   10.10.9.10 / 10.10.10.10        │   │
  │  │ • Bastion + NAT Gateway     │      │ • App ASG — Flask + Gunicorn       │   │
  │  │   10.0.1.0/24               │      │   10.10.1.0/24 / 10.10.2.0/24      │   │
  │  │ • TGW subnets               │      │ • Amazon RDS MySQL 8.0             │   │
  │  │   10.0.4.0/24 . 10.0.5.0/24 │      │   10.10.3.0/24 / 10.10.4.0/24      │   │
  │  └──────────────┬──────────────┘      │ • TGW subnets: 10.10.5/.6.0/24    │   │
  │                 │                     │ • VPC endpoints: 10.10.7/.8.0/24  │   │
  │                 │                     └──────────────────┬─────────────────┘   │
  │                 └──────────────────┐                      │                     │
  │                                    ▼                      ▼                     │
  │                         ┌──────────────────────────────────┐                   │
  │                         │        🔀 AWS Transit Gateway     │                   │
  │                         │             ASN 64512             │                   │
  │                         └────────────────┬─────────────────┘                   │
  └──────────────────────────────────────────┼─────────────────────────────────────┘
                                             │
                                             │ 🔒 Two IPsec tunnels + eBGP
                                             │ IKEv1 / AES128-SHA1
                                             ▼
  ┌──────────────────────────────────────────────────────────────────────────────┐
  │ 🖥️ Simulated On-Premises — eu-north-1                                        │
  │                                                                              │
  │  ┌────────────────────────────────────────────────────────────────────────┐  │
  │  │ 🏭 On-Premises VPC — 192.168.0.0/16                                    │  │
  │  │                                                                        │  │
  │  │ • 🔥 FortiGate 8.0.2 VM (ASN 65000)                                    │  │
  │  │   ├─ WAN port1: 192.168.1.10 / existing Elastic IP                     │  │
  │  │   └─ LAN port2: 192.168.2.10                                           │  │
  │  │ • 🖥️ LAN server: 192.168.2.20 — Amazon Linux 2023                      │  │
  │  └────────────────────────────────────────────────────────────────────────┘  │
  └──────────────────────────────────────────────────────────────────────────────┘
```

### 🔄 Traffic and Routing

1. 🌍 Internet users reach CloudFront over HTTPS.
2. 🛡️ AWS WAF inspects requests with AWS managed rule groups.
3. ☁️ CloudFront sends traffic through a VPC Origin to the internal ALB.
4. 🔀 The ALB routes traffic across Transit Gateway to the internal NLB.
5. ⚖️ The NLB distributes HTTP traffic to Flask instances in the Auto Scaling Group.
6. 🗄️ The application instances use private MySQL connectivity to RDS.
7. 🔒 Two FortiGate IPsec tunnels and eBGP provide hybrid connectivity to the on-premises VPC.

---

## 🎯 Project Objectives

- 🌐 **Hybrid Connectivity:** Connect AWS and a simulated on-premises data center.
- 🔀 **Central Routing:** Use AWS Transit Gateway for hub-and-spoke routing.
- 🔁 **VPN Resilience:** Exchange routes over two IPsec tunnels and dynamic eBGP.
- 🛡️ **Secure Delivery:** Publish private application infrastructure through CloudFront and WAF.
- 📈 **Scalable Application:** Run Flask with Gunicorn across an Auto Scaling Group.
- 🗄️ **Database Isolation:** Keep RDS MySQL in private application subnets.
- 🧱 **Infrastructure as Code:** Provision the complete environment with Terraform.

---

## 📦 Project Scope

| 🔵 Area | 🟠 Main Components |
| :--- | :--- |
| 🌐 **Hybrid network** | Hub and application VPCs, Transit Gateway, route tables, VPN, and FortiGate |
| 🚪 **Application ingress** | CloudFront VPC Origin, Internal ALB, and Internal NLB |
| 🧩 **Application tier** | Amazon Linux 2023, Flask/Gunicorn, S3 application bundle, and Auto Scaling |
| 🗄️ **Data tier** | Private Amazon RDS for MySQL 8.0 |
| 🛠️ **Operations** | Bastion host, Systems Manager IAM role, and private AWS VPC endpoints |
| 🛡️ **Edge security** | AWS WAF Common Rule Set and Known Bad Inputs rule groups |

---

## 🗺️ Project Breakdown

| Phase | What It Delivers |
| :--- | :--- |
| 🟦 **Network Foundation** | Hub and application VPCs, subnets, route tables, NAT Gateway, and TGW attachments |
| 🟧 **Hybrid Connectivity** | FortiGate appliance, AWS VPN connection, IPsec tunnels, and eBGP route exchange |
| 🟪 **Application Platform** | S3 bundle, load balancers, Auto Scaling Group, and Gunicorn application service |
| 🟨 **Secure Ingress** | CloudFront VPC Origin, Internal ALB, CloudFront distribution, and AWS WAF |
| 🟩 **Operations** | Bastion access, Systems Manager permissions, and private AWS service endpoints |

---

## 🗂️ Repository Layout

| 📄 File(s) | 🔧 Responsibility |
| :--- | :--- |
| `backend.tf` | Terraform providers, regions, profile, backend, and required versions |
| `Hub_VPC.tf`, `Hub_Routing_Tables.tf`, `Hub_TGW_Attachment.tf` | Hub network, subnets, routing, NAT, and Transit Gateway attachment |
| `Spoke1_App_VPC.tf`, `app_routes.tf`, `app_tgw_attachment.tf` | Application VPC, subnets, routing, and TGW attachment |
| `TGW.tf`, `vpn_connection.tf` | Transit Gateway, routes, and hybrid VPN connection |
| `On-prem_VPC.tf`, `onprem-RT.tf`, `onprem-ENIs&SGs&EIP.tf` | Simulated on-premises network and Elastic IP resources |
| `FGT.tf`, `fgt-bootstrap.tftpl`, `on-prem-server.tf` | FortiGate deployment/bootstrap and on-premises LAN server |
| `alb.tf`, `nlb.tf`, `nlb_networking.tf`, `cloudfront.tf`, `waf.tf` | Edge, ALB, NLB, CloudFront, and WAF resources |
| `asg.tf`, `app_deploy.tf`, `app_endpoints.tf`, `security.tf`, `data.tf` | Application deployment, compute, IAM, endpoints, and RDS |
| `Bastion.tf` | Public hub bastion host |
| `deployment_app.zip` | Flask application bundle uploaded to S3 |

---

## ✅ Prerequisites

- 🧰 Terraform `>= 1.10`
- 🔑 AWS CLI credentials with permissions for both regions
- 👤 An AWS CLI profile named `hybrid-connectivity`
- 🪣 An S3 backend bucket named `hybrid-connectivity-tfstate` in `us-east-1`
- 🔥 An existing FortiGate Customer Gateway and Elastic IP in `eu-north-1`
- 🔐 Existing EC2 key pairs for the bastion, application, FortiGate, and on-premises server roles
- 📦 A valid `deployment_app.zip` containing the app entry point and `requirements.txt`

> [!IMPORTANT]
> The backend bucket, Customer Gateway, Elastic IP, and EC2 key pairs are prerequisites. Terraform looks them up but does not create them.

---

## 🚀 Configure and Deploy

1. Configure the `hybrid-connectivity` AWS CLI profile.
2. Set a unique database password:

   ```bash
   export TF_VAR_db_password='replace-with-a-strong-unique-password'
   ```

3. Initialize Terraform:

   ```bash
   terraform fmt -recursive
   terraform init
   ```

4. Validate and review the infrastructure:

   ```bash
   terraform validate
   terraform plan
   ```

5. Deploy after confirming the account, prerequisites, regions, and expected costs:

   ```bash
   terraform apply
   ```

### 📤 Useful Outputs

```bash
terraform output application_url
terraform output cloudfront_domain_name
terraform output rds_endpoint
terraform output bastion_public_ip
```

---

## 🔐 Security, Availability, and Cost Notes

> [!WARNING]
> **Lab configuration:** The bastion and FortiGate administrative rules currently allow `0.0.0.0/0`. Restrict SSH and HTTPS access to trusted source addresses before use.

- 🔑 Override the placeholder RDS password and protect Terraform state as sensitive data.
- 🧯 RDS is private but configured as single-AZ (`multi_az = false`).
- ⚖️ Application instances span two Availability Zones, while RDS remains a separate availability consideration.
- 💰 The stack creates billable NAT Gateway, Transit Gateway, VPN, CloudFront, load balancer, EC2, and RDS resources.
- 🔒 Review IAM, security groups, public exposure, and FortiGate management access before deployment.

---

## 🧪 Validation and Teardown

```bash
terraform fmt -check -recursive
terraform validate
terraform plan
```

When the lab is no longer needed:

```bash
terraform destroy
```

> [!CAUTION]
> The deployment S3 bucket uses `force_destroy = true`. Destroying the stack deletes the application bundle stored there.
