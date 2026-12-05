# 🌐 AWS Hybrid Cloud Connectivity & Cyber Shield Platform

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.10-623CE4?logo=terraform&logoColor=white)](https://www.terraform.io/)
[![AWS](https://img.shields.io/badge/AWS-Multi--Region%20%7C%20TGW%20%7C%20WAF%20%7C%20CloudFront-FF9900?logo=amazon-aws&logoColor=white)](https://aws.amazon.com/)
[![FortiGate](https://img.shields.io/badge/FortiGate-8.0.2%20IPsec%20%26%20BGP-EE3124?logo=fortinet&logoColor=white)](https://www.fortinet.com/)
[![Python](https://img.shields.io/badge/App-Python%20Flask%20%2B%20MySQL%208.0-3776AB?logo=python&logoColor=white)](https://flask.palletsprojects.com/)

A production-grade, **100% Infrastructure-as-Code (Terraform)** multi-region hybrid cloud architecture connecting a simulated **On-Premises Data Center (`eu-north-1`)** to an **AWS Hub-and-Spoke Cloud Environment (`us-east-1`)** over redundant **IPsec Site-to-Site VPN tunnels with dynamic eBGP routing**, hosting the **Cyber Shield (منصة درع السايبر)** cybersecurity learning platform behind **AWS WAF**, **Amazon CloudFront (VPC Origin)**, an **Internal ALB**, a **Cross-VPC Internal NLB**, **Auto Scaling**, and **Amazon RDS MySQL**.

---

## 🏗️ End-to-End Architecture Overview

```text
                        [ Internet Users ]
                                │
                                ▼
                 ┌─────────────────────────────┐
                 │  AWS WAFv2 + CloudFront     │  (Managed Common & BadInputs Rules, HTTPS)
                 └──────────────┬──────────────┘
                                │ VPC Origin (HTTP/80)
  ┌─────────────────────────────┼─────────────────────────────────────────────────┐
  │ AWS Cloud (us-east-1)       ▼                                                 │
  │  ┌──────────────────────────────────────────────────────┐                     │
  │  │ Hub VPC (10.0.0.0/16)                                │                     │
  │  │  • Internal ALB (hub-pvt-ALB-a/b: 10.0.2.0/24, .3.0) │                     │
  │  │  • Public Bastion + NAT GW (hub-pub-a: 10.0.1.0/24)  │                     │
  │  │  • TGW Subnets (10.0.4.0/24, 10.0.5.0/24)            │                     │
  │  └──────────────────────────┬───────────────────────────┘                     │
  │                             │                                                 │
  │                             ▼                                                 │
  │               ┌───────────────────────────┐                                   │
  │               │   AWS Transit Gateway     │◄───────┐                          │
  │               │       (ASN 64512)         │        │                          │
  │               └─────────────┬─────────────┘        │ Active-Active IPsec VPN  │
  │                             │                      │   + Dynamic eBGP         │
  │  ┌──────────────────────────▼──────────────────┐   │  (IKEv1 / AES128-SHA1)   │
  │  │ Spoke 1 Application VPC (10.10.0.0/16)      │   │                          │
  │  │  • Internal NLB (10.10.9.10 & 10.10.10.10)  │   │                          │
  │  │  • Auto Scaling Group (Flask + Gunicorn)    │   │                          │
  │  │    Subnets: 10.10.1.0/24 & 10.10.2.0/24     │   │                          │
  │  │  • Amazon RDS MySQL 8.0 (db.t3.micro)       │   │                          │
  │  │    Subnets: 10.10.3.0/24 & 10.10.4.0/24     │   │                          │
  │  │  • TGW Subnets: 10.10.5.0/24 & 10.10.6.0/24 │   │                          │
  │  │  • PrivateLink Endpoints (SSM, Logs, S3)    │   │                          │
  │  │    Subnets: 10.10.7.0/24 & 10.10.8.0/24     │   │                          │
  │  └─────────────────────────────────────────────┘   │                          │
  └────────────────────────────────────────────────────┼──────────────────────────┘
                                                       │
  ┌────────────────────────────────────────────────────┼──────────────────────────┐
  │ Simulated On-Premises (eu-north-1)                 ▼                          │
  │  ┌─────────────────────────────────────────────────────────────────────────┐  │
  │  │ On-Premises VPC (192.168.0.0/16)                                        │  │
  │  │  • FortiGate 8.0.2 VM (ASN 65000)                                       │  │
  │  │     ├─ port1 WAN (192.168.1.10 / EIP 13.62.124.236) ◄── Admin & DNAT    │  │
  │  │     └─ port2 LAN (192.168.2.10)                                         │  │
  │  │  • On-Premises LAN Server (192.168.2.20, Amazon Linux 2023)             │  │
  │  └─────────────────────────────────────────────────────────────────────────┘  │
  └───────────────────────────────────────────────────────────────────────────────┘
