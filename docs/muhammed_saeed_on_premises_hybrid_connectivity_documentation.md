# 🌉 Hybrid Cloud Connectivity & On-Premises Edge Infrastructure
**Author:** Muhammed Saeed  
**Domain:** Simulated On-Premises Data Center (`eu-north-1`), FortiGate NGFW Edge, Site-to-Site IPsec VPN, Dynamic eBGP Routing & Bastion/DNAT Administration  
**Repository:** [AWS-Hybrid-Connectivity](https://github.com/Muhammed1Saeed/AWS-Hybrid-Connectivity)

---

## 1. Executive Summary & Architectural Role

Within the multi-region **AWS Hybrid Cloud Connectivity & Cyber Shield** project, my responsibility was designing, automating, and validating the **On-Premises Data Center (`eu-north-1`)** and the **encrypted hybrid network bridge** connecting it to the AWS Cloud Hub-and-Spoke environment (`us-east-1`).

Using **100% Infrastructure-as-Code (Terraform >= 1.10)**, I built an automated edge network centered around a **FortiGate 8.0.2 Next-Generation Firewall (`ASN 65000`)** that establishes **active-active redundant IPsec Site-to-Site VPN tunnels** to an **AWS Transit Gateway (`ASN 64512`)**, exchanges routes dynamically via **eBGP**, and provides secure **SSH DNAT port-forwarding** for cross-region hybrid administration.

---

## 2. End-to-End Hybrid Topology (My Domain)

```text
  [ Administrator Workstation ]
               │
               │ SSH (-p 2222) / HTTPS Management
               ▼
  ┌─────────────────────────────────────────────────────────────────────────┐
  │ Simulated On-Premises VPC: on-prem (192.168.0.0/16) — eu-north-1        │
  │                                                                         │
  │  ┌───────────────────────────────────────────────────────────────────┐  │
  │  │ OnPrem-FortiGate (FortiOS 8.0.2 • t3.small • BGP ASN 65000)       │  │
  │  │                                                                   │  │
  │  │  • port1 (WAN): 192.168.1.10  ◄── Elastic IP: 13.62.124.236       │  │
  │  │  • port2 (LAN): 192.168.2.10  (source_dest_check = false)         │  │
  │  │  • Policy 3 (DNAT VIP): port1:2222 ──► 192.168.2.20:22 (SNAT)     │  │
  │  │  • Policy 1 & 2: Bidirectional LAN <-> AWS-TGW-T1 / AWS-TGW-T2    │  │
  │  └───────────────┬───────────────────────────────────┬───────────────┘  │
  │                  │ (LAN Subnet: 192.168.2.0/24)      │                  │
  │                  ▼                                   │                  │
  │  ┌───────────────────────────────┐                   │                  │
  │  │ OnPrem-LAN-Server             │                   │                  │
  │  │ 192.168.2.20 (AL2023)         │                   │                  │
  │  └───────────────────────────────┘                   │                  │
  └──────────────────────────────────────────────────────┼──────────────────┘
                                                         │
                         Active-Active IPsec VPN (IKEv1 / AES128-SHA1 / MTU 1427)
                         Dynamic eBGP Peering (ASN 65000 <──> ASN 64512)
                                                         │
                                                         ▼
                                        ┌─────────────────────────────────┐
                                        │ AWS Transit Gateway (us-east-1) │
                                        │  • Hub VPC:     10.0.0.0/16     │
                                        │  • Spoke 1 VPC: 10.10.0.0/16    │
                                        └─────────────────────────────────┘
```

---

## 3. Terraform Files Owned & Technical Breakdown

| File | Purpose & Key Resources Provisioned |
| :--- | :--- |
| **`On-prem_VPC.tf`** | Creates the simulated On-Premises VPC (`192.168.0.0/16`) in `eu-north-1` (`aws.onprem` provider alias), an Internet Gateway (`OnPrem-IGW`), a Public WAN subnet (`192.168.1.0/24`), and a Private LAN subnet (`192.168.2.0/24`). |
| **`onprem-ENIs&SGs&EIP.tf`** | Provisions dual Elastic Network Interfaces for FortiGate (`port1` WAN at `192.168.1.10` and `port2` LAN at `192.168.2.10`), disables AWS `source_dest_check` on the LAN ENI so transit packets aren't dropped, configures WAN/LAN Security Groups (allowing IPsec `UDP 500/4500`, HTTPS `443`, SSH `22`, and DNAT `2222`), and binds the static Elastic IP (`13.62.124.236`). |
| **`onprem-RT.tf`** | Configures the WAN Route Table (`0.0.0.0/0` $\rightarrow$ `OnPrem-IGW`) and the Private LAN Route Table, forwarding all AWS Cloud CIDRs (`10.0.0.0/16` Hub and `10.10.0.0/16` Spoke 1) as well as default internet traffic to FortiGate's LAN ENI (`192.168.2.10`). |
| **`FGT.tf`** | Deploys the **FortiGate 8.0.2 VM** (`t3.small`) in `eu-north-1` with dual ENIs attached, rendering `fgt-bootstrap.tftpl` via Terraform's `templatefile()` function directly into EC2 `user_data` for zero-touch provisioning. |
| **`fgt-bootstrap.tftpl`** | Complete FortiOS CLI bootstrap template dynamically populated with AWS VPN tunnel public IPs, Pre-Shared Keys (PSKs), `/30` inside link-local IPs, MTU `1427`, eBGP neighbors, blackhole summary route, firewall policies (`1`–`3`), and the SSH DNAT Virtual IP. |
| **`on-prem-server.tf`** | Launches the **On-Premises LAN Server (`192.168.2.20`)** running Amazon Linux 2023 in the private LAN subnet with a Security Group permitting SSH (`TCP 22`) and ICMP diagnostics from `192.168.0.0/16`, `10.0.0.0/16`, and `10.10.0.0/16`. |
| **`vpn_connection.tf`** | Provisions the AWS `aws_vpn_connection` (`Hybrid-S2S-VPN`) in `us-east-1` linking the On-Premises Customer Gateway (`ASN 65000`) to the AWS Transit Gateway (`ASN 64512`) with dynamic BGP routing enabled (`static_routes_only = false`). |

---

## 4. Network & Security Architecture Details

### A. IP Addressing & Interface Matrix

| Component / Interface | Subnet | Private IP | Public IP | Role |
| :--- | :--- | :--- | :--- | :--- |
| **FortiGate `port1` (WAN)** | `192.168.1.0/24` | `192.168.1.10` | `13.62.124.236` | IPsec tunnel termination, GUI/SSH admin, DNAT ingress |
| **FortiGate `port2` (LAN)** | `192.168.2.0/24` | `192.168.2.10` | None | Default gateway for On-Premises LAN (`source_dest_check = false`) |
| **On-Premises LAN Server** | `192.168.2.0/24` | `192.168.2.20` | None | Internal workload & hybrid SSH jump host into AWS VPCs |
| **VPN Tunnel 1 (`AWS-TGW-T1`)** | `169.254.x.x/30` | `.2` (FGT) / `.1` (AWS) | Dynamic AWS Endpoint | Primary active-active IPsec + eBGP peering link |
| **VPN Tunnel 2 (`AWS-TGW-T2`)** | `169.254.y.y/30` | `.2` (FGT) / `.1` (AWS) | Dynamic AWS Endpoint | Secondary redundant IPsec + eBGP peering link |

### B. IPsec & Dynamic eBGP Design (`fgt-bootstrap.tftpl`)
* **Phase 1 & Phase 2 Cryptography:** IKEv1, `AES128-SHA1`, Diffie-Hellman Group 2, `auto-negotiate enable`, and Dead Peer Detection (`dpd on-demand`).
* **Fragmentation Prevention:** Configured `set mtu-override enable` and `set mtu 1427` on both `AWS-TGW-T1` and `AWS-TGW-T2` tunnel interfaces to account for IPsec ESP overhead and prevent TCP MSS blackholing across regions.
* **Dynamic Route Exchange (eBGP):**
  * FortiGate (`ASN 65000`, `router-id 192.168.1.10`) advertises the aggregate On-Premises CIDR **`192.168.0.0/16`** backed by a local blackhole route (`config router static`) so BGP always maintains a stable NLRI advertisement.
  * Enabled `ebgp-multipath enable` so FortiGate load-balances traffic across both active tunnels simultaneously.
  * Dynamically learns **`10.0.0.0/16`** (Hub VPC) and **`10.10.0.0/16`** (Spoke 1 App VPC) from AWS Transit Gateway (`ASN 64512`).

### C. Firewall & DNAT Policy Design (3-Policy Evaluation License Optimization)
Because the FortiGate evaluation VM supports a maximum of **3 active firewall policies**, the security policy table was engineered cleanly within that budget:

1. **Policy 1 (`AWS-to-OnPrem`):** `AWS-TGW-T1`, `AWS-TGW-T2` $\rightarrow$ `port2` (`ALL`, `NAT Disabled`) — Preserves exact AWS source IPs (`10.0.x.x`, `10.10.x.x`) entering the LAN.
2. **Policy 2 (`OnPrem-to-AWS`):** `port2` $\rightarrow$ `AWS-TGW-T1`, `AWS-TGW-T2` (`ALL`, `NAT Disabled`) — Preserves exact On-Premises source IP (`192.168.2.20`) so AWS Security Groups can filter by `192.168.0.0/16`.
3. **Policy 3 (`DNAT-SSH-to-LAN-Server`):** `port1` $\rightarrow$ `port2` via Virtual IP `VIP-LAN-Server-SSH` (`TCP 2222` $\rightarrow$ `192.168.2.20:22`, `SSH`, **`NAT Enabled`**) — Translates external SSH connections to FortiGate's LAN IP (`192.168.2.10`), allowing seamless SSH access from an external workstation without assigning a public IP to the LAN server.

---

## 5. Engineering Challenges Solved

1. **DNAT Asymmetric / Source-Check Drop on LAN Interface:**
   * *Issue:* Initial SSH DNAT connections to `13.62.124.236:2222` timed out because forwarded packets left `port2` carrying the administrator's public source IP, which failed AWS's default ENI source/destination check and `OnPrem-LAN-Server-SG` CIDR rules.
   * *Resolution:* Enabled SNAT (`set nat enable`) on Firewall Policy 3 and set `source_dest_check = false` on FortiGate's LAN ENI in `onprem-ENIs&SGs&EIP.tf`.
2. **Bootstrap Policy Parsing Order:**
   * *Issue:* Splitting `config firewall policy` across separate blocks and referencing `VIP-LAN-Server-SSH` before defining `config firewall vip` prevented Policy 3 from loading cleanly on cold boot.
   * *Resolution:* Defined `config firewall vip` prior to a single unified `config firewall policy` block (`edit 1` through `edit 3`) followed by `execute cfg save` and `set cfg-save automatic`.
3. **Cross-VPC Security Group & Return Path Alignment:**
   * *Issue:* ICMP `ping` and SSH tests from `192.168.2.20` to `10.0.0.0/16` and `10.10.0.0/16` required explicit return routes and Layer-3/4 rules on the unencrypted inner packets.
   * *Resolution:* Standardized inbound Security Group rules across Hub and Spoke 1 to permit `TCP 22` and `All ICMP - IPv4` from `192.168.0.0/16`, paired with Transit Gateway route propagation for `192.168.0.0/16`.

---

## 6. Verification & Operational Runbook

### 1. Verify IPsec Tunnels & eBGP Neighbors (FortiGate CLI)
```fortios
get vpn ipsec tunnel summary
get router info bgp summary
get router info routing-table bgp
```
* **Expected Result:** Both `AWS-TGW-T1` and `AWS-TGW-T2` are `UP`; BGP neighbors (`ASN 64512`) show `Established` state with `10.0.0.0/16` and `10.10.0.0/16` installed in the RIB.

### 2. Cross-Region SSH Jump & End-to-End Connectivity Test
```bash
# 1. Start local SSH agent and load key pair
ssh-add my-key-pair.pem

# 2. SSH through FortiGate DNAT (port 2222) into On-Premises LAN Server (192.168.2.20)
ssh -A -p 2222 -i my-key-pair.pem ec2-user@13.62.124.236

# 3. From 192.168.2.20, verify ICMP & SSH across the IPsec VPN + TGW to AWS VPCs
ping -c 4 <hub-private-ip>      # 10.0.0.0/16 (0% packet loss)
ping -c 4 <spoke1-private-ip>   # 10.10.0.0/16 (0% packet loss)
ssh ec2-user@<spoke1-private-ip>
```