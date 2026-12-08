# TECHNICAL DOCUMENTATION

# AWS Hybrid Connectivity
## Spoke 1 Application Delivery, Auto Scaling & CloudFront/WAF Integration

**Enterprise AWS Hybrid Connectivity & Secure Multi-Tier Architecture**

---

| Field | Details |
|---|---|
| **Prepared by** | Eyad Mohammed Shaltoot |
| **Group ID** | ONL5_ISS11_S1 |
| **Track** | AWS Security Cloud Computing — Digital Egypt Pioneers Initiative (DEPI / Rowad Masr) |
| **Project** | Enterprise AWS Hybrid Connectivity & Secure Multi-Tier Architecture |
| **Assigned Module** | Spoke 1 Internal Network Load Balancer, Auto Scaling Application Tier, Hub Internal ALB, CloudFront Edge Delivery & AWS WAF Integration |

---

## Table of Contents

1. [Executive Summary & Individual Scope](#1-executive-summary--individual-scope)
2. [Architectural Design & Traffic Flow](#2-architectural-design--traffic-flow)
3. [Infrastructure-as-Code (Terraform) Implementation Details](#3-infrastructure-as-code-terraform-implementation-details)
   - [3.1 Spoke 1 NLB Networking](#31-spoke-1-nlb-networking-nlb_networkingtf)
   - [3.2 Internal Network Load Balancer](#32-internal-network-load-balancer-nlbtf)
   - [3.3 Application Auto Scaling](#33-application-auto-scaling-asgtf)
   - [3.4 Hub Internal Application Load Balancer](#34-hub-internal-application-load-balancer-albtf)
   - [3.5 CloudFront Edge Delivery](#35-cloudfront-edge-delivery-cloudfronttf)
   - [3.6 AWS WAF Protection](#36-aws-waf-protection-waftf)
4. [Security Controls & Network Isolation](#4-security-controls--network-isolation)
5. [Deployment & End-to-End Validation Plan](#5-deployment--end-to-end-validation-plan)
6. [Known Considerations & Future Hardening](#6-known-considerations--future-hardening)

---

## 1. Executive Summary & Individual Scope

Within the enterprise Hub-and-Spoke Hybrid Cloud Architecture developed by group **ONL5_ISS11_S1**, my assigned scope covers the implementation of the application traffic-delivery path and its supporting Terraform infrastructure.

The module integrates the following engineering components:

1. **Spoke 1 Application Traffic Delivery:** Provisioning an Internal Network Load Balancer (NLB) in Spoke 1 and dedicated NLB subnets with routing toward the Hub through the AWS Transit Gateway.
2. **Automated Application Compute:** Defining an EC2 Launch Template and an Auto Scaling Group (ASG) that launches application instances across the two Spoke 1 application subnets and registers them with the NLB Target Group.
3. **Hub Application Entry Point:** Deploying an Internal Application Load Balancer (ALB) in the Hub VPC and configuring its target group to forward traffic to the private NLB IP addresses in Spoke 1.
4. **Edge Delivery & Web Protection:** Integrating Amazon CloudFront with a CloudFront VPC Origin targeting the internal Hub ALB, and associating an AWS WAF Web ACL with the CloudFront distribution.

The implementation is defined declaratively through Terraform to support repeatable provisioning, infrastructure consistency, and integration with the team's existing Hub-and-Spoke network.

## 2. Architectural Design & Traffic Flow

The design places the application instances and NLB in Spoke 1 while the internal ALB is deployed in the Hub VPC. CloudFront provides the public edge entry point, and AWS WAF applies managed web-protection rules at the CloudFront layer.

### High-Level Traffic Path

```mermaid
flowchart TD
    U[Internet Users] --> HTTPS[Amazon CloudFront<br/>HTTPS Edge Entry]
    HTTPS --> WAF[AWS WAF Web ACL<br/>Managed Rule Groups]
    WAF --> VO[CloudFront VPC Origin]
    VO --> ALB[Hub Internal ALB<br/>HTTP :80]
    ALB --> TGALB[Hub Target Group<br/>NLB Private IP Targets]
    TGALB --> TGW[AWS Transit Gateway]
    TGW --> NLB[Spoke 1 Internal NLB<br/>TCP :80]
    NLB --> TGNLB[Spoke 1 Application Target Group]
    TGNLB --> EC1[ASG EC2 App Instance 1]
    TGNLB --> EC2[ASG EC2 App Instance 2]
    EC1 --> DB[(Existing Data Tier / RDS<br/>subject to configured SG rules)]
    EC2 --> DB
```

### Network Placement

| Component | Network Placement | Purpose |
|---|---|---|
| CloudFront Distribution | AWS global edge network | Public HTTPS entry point and edge delivery |
| CloudFront VPC Origin | Connects CloudFront to Hub internal ALB | Private origin connectivity |
| Hub Internal ALB | Hub private ALB subnets (`10.0.2.0/24`, `10.0.3.0/24`) | HTTP application-layer routing |
| Hub ALB Target Group | Hub VPC, IP target type | Uses Spoke 1 NLB private IPs as targets |
| Spoke 1 Internal NLB | Dedicated Spoke 1 subnets (`10.10.9.0/24`, `10.10.10.0/24`) | Private TCP traffic distribution |
| Spoke 1 ASG | Application subnets (`10.10.1.0/24`, `10.10.2.0/24`) | Launches and maintains application EC2 instances |
| Transit Gateway | Existing Hub-and-Spoke connectivity | Routes traffic between Hub and Spoke 1 |

**Traffic flow:** Internet client → CloudFront/WAF → CloudFront VPC Origin → Hub Internal ALB → Transit Gateway → Spoke 1 Internal NLB → ASG application instances.

The load balancers and application instances are configured as private resources; the intended public entry point is CloudFront.

## 3. Infrastructure-as-Code (Terraform) Implementation Details

The assigned resources are implemented in separate Terraform files to keep the module organized and reduce unnecessary edits to the team's existing infrastructure configuration.

### 3.1 Spoke 1 NLB Networking (`nlb_networking.tf`)

- **Dedicated Subnets:** Creates two NLB subnets in Spoke 1:
  - `10.10.9.0/24` in `us-east-1a`
  - `10.10.10.0/24` in `us-east-1b`
- **Dedicated Route Table:** Associates both NLB subnets with a dedicated route table.
- **Hub Connectivity:** Adds a route for Hub CIDR `10.0.0.0/16` through the existing AWS Transit Gateway and depends on the Spoke 1 TGW attachment.
- **NLB Security Group:** Permits TCP/80 ingress from the Hub VPC CIDR and allows outbound traffic.

These resources provide subnet placement and routing for the private NLB across two Availability Zones.

### 3.2 Internal Network Load Balancer (`nlb.tf`)

- **Internal NLB:** Creates `spoke1-internal-nlb` with `internal = true` and network load balancer type.
- **Multi-AZ Placement:** Uses the dedicated NLB subnets in `us-east-1a` and `us-east-1b`, with configured private addresses `10.10.9.10` and `10.10.10.10`.
- **Target Group:** Defines an instance target group on TCP/80 for the application EC2 instances.
- **Health Checks:** Uses HTTP health checks on `/` to evaluate application target availability.
- **Listener:** Configures a TCP/80 listener that forwards traffic to the Spoke 1 application Target Group.

The NLB provides a private, Layer 4 distribution point for application traffic inside Spoke 1.

### 3.3 Application Auto Scaling (`asg.tf`)

- **Application Security Group:** `asg_app_sg` allows HTTP/80 inbound only from the Internal NLB Security Group. Outbound traffic is allowed for application operations.
- **Launch Template:** Defines application EC2 launch settings:
  - AMI: `ami-04168d7eebf5a4968` (team-provided application AMI)
  - Instance type: `t3.micro`
  - Security Group: `asg_app_sg`
  - IAM Instance Profile: existing `app_profile`
- **Auto Scaling Group:** Configured with:
  - Minimum capacity: `2`
  - Desired capacity: `2`
  - Maximum capacity: `3`
  - Application subnets: Spoke 1 App-A and App-B
  - NLB Target Group registration through `target_group_arns`
  - ELB health checks with a 300-second grace period
- **Target Tracking Policy:** Uses `ASGAverageCPUUtilization` with a target value of 50%.

The Auto Scaling Group requests the desired number of instances from AWS using the Launch Template. Instances launched by the ASG are registered with the NLB Target Group automatically through the ASG configuration. The existing standalone EC2 resources in `compute.tf` are separate from the ASG-managed instances.

### 3.4 Hub Internal Application Load Balancer (`alb.tf`)

- **Internal ALB:** Deploys an Application Load Balancer in the Hub private ALB subnets.
- **ALB Security Group:** Allows HTTP/80 ingress from the CloudFront origin-facing managed prefix list.
- **IP Target Group:** Defines an HTTP target group using IP target type.
- **Spoke 1 NLB Targets:** Registers the configured NLB private IP addresses `10.10.9.10` and `10.10.10.10` on port 80.
- **Listener:** Configures an HTTP/80 listener to forward requests to the NLB IP target group.
- **CloudFront VPC Origin:** Defines a VPC Origin that uses the internal Hub ALB as its origin endpoint.

This layer connects CloudFront's private origin path to the application network through the Hub-and-Spoke Transit Gateway architecture.

### 3.5 CloudFront Edge Delivery (`cloudfront.tf`)

- **Distribution:** Creates an enabled Amazon CloudFront distribution.
- **Origin:** Uses the Hub Internal ALB DNS name and its CloudFront VPC Origin configuration.
- **Viewer Protocol:** Redirects HTTP viewers to HTTPS.
- **Cache Behavior:** Uses the AWS managed `CachingDisabled` cache policy, appropriate for a dynamic application path where caching is intentionally disabled.
- **Origin Request Policy:** Uses the AWS managed `AllViewer` policy to forward viewer request information to the origin.
- **TLS Certificate:** Uses the default CloudFront certificate for the distribution domain.
- **WAF Association:** Attaches the AWS WAF Web ACL to the CloudFront distribution.

CloudFront is the intended public-facing entry point; the internal ALB and Spoke 1 NLB remain private origin components.

### 3.6 AWS WAF Protection (`waf.tf`)

- **Web ACL Scope:** Defines a WAF Web ACL with `scope = "CLOUDFRONT"`.
- **Default Action:** Allows requests unless a configured rule matches.
- **AWS Managed Common Rule Set:** Adds AWS-managed common web threat protections.
- **AWS Managed Known Bad Inputs Rule Set:** Adds managed protections for known malicious input patterns.
- **Visibility:** Enables CloudWatch metrics and sampled request visibility for the rules and Web ACL.

AWS WAF provides a managed rule-based inspection layer associated with the CloudFront distribution.

## 4. Security Controls & Network Isolation

The module uses layered controls to reduce direct exposure of application resources and restrict traffic to intended paths.

| Security Layer | Control | Intended Effect |
|---|---|---|
| Edge | CloudFront HTTPS viewer policy | Redirects HTTP viewer requests to HTTPS |
| Web Filtering | AWS WAF managed rule groups | Inspects edge requests against managed protections |
| Origin Access | CloudFront VPC Origin | Connects CloudFront to a private Hub ALB |
| Hub Entry | Internal ALB + CloudFront origin-facing prefix list in SG | Limits ALB ingress to CloudFront origin-facing traffic |
| Hub-to-Spoke Routing | Transit Gateway and VPC route tables | Enables private connectivity between Hub and Spoke 1 |
| Spoke Ingress | Internal NLB | Provides private application traffic distribution |
| App Instances | ASG application SG permits HTTP only from NLB SG | Restricts direct application ingress |
| Availability | Multi-AZ ASG and load balancer placement | Spreads application delivery across Availability Zones |
| Compute Management | Existing IAM Instance Profile | Supplies the configured instance role to launched EC2s |

The exact effective security posture depends on the complete team's Terraform configuration and on runtime verification of routing, security group rules, and load balancer health.

## 5. Deployment & End-to-End Validation Plan

The Terraform configuration was prepared and locally checked before shared deployment. **AWS runtime validation should only be recorded as completed after the team performs an approved `terraform apply` and tests the live resources.**

### Local Configuration Checks

- `terraform fmt` on the new module files.
- `terraform validate` to confirm Terraform configuration syntax and internal references.
- `git diff --check` to identify whitespace or patch issues.
- Changes committed and pushed to the assigned Git branch for team review.

### AWS Runtime Validation Checklist

After the Team Leader deploys the shared Terraform configuration:

- [ ] Confirm the ASG reaches desired capacity of two EC2 instances.
- [ ] Confirm both ASG instances are in the intended Spoke 1 application subnets / Availability Zones.
- [ ] Confirm ASG instances are registered in the Spoke 1 NLB Target Group.
- [ ] Confirm NLB Target Group health checks report healthy application targets.
- [ ] Confirm the Hub ALB Target Group can reach both NLB private IP targets.
- [ ] Confirm Hub ALB listener forwards HTTP traffic to the Spoke 1 NLB.
- [ ] Confirm CloudFront VPC Origin becomes available and connects to the internal ALB.
- [ ] Confirm CloudFront distribution deploys successfully and its WAF Web ACL is associated.
- [ ] Test the application endpoint through the CloudFront distribution domain over HTTPS.
- [ ] Review CloudFront, ALB, NLB, ASG, and WAF monitoring for errors or unhealthy targets.
- [ ] Confirm the intended private resources do not have public IP addresses or direct public ingress.

No live test result, request count, or resource deployment total should be claimed until it has been confirmed from the deployed environment.

## 6. Known Considerations & Future Hardening

The current module focuses on the infrastructure traffic path, load balancing, automated compute provisioning, and edge WAF integration. The following items should be considered during deployment testing and future hardening:

- **Cross-VPC Target Health:** Verify routing and health-check connectivity between the Hub ALB IP target group and the Spoke 1 NLB private IP targets through the Transit Gateway.
- **Application Health Endpoint:** Confirm the AMI's application is listening on port 80 and returns a suitable status code for the configured health-check path `/`.
- **ASG and Existing EC2 Resources:** The ASG creates its own instances from the Launch Template. Existing standalone EC2s defined in `compute.tf` remain separately managed unless the architecture is deliberately changed.
- **CloudFront Origin Request Policy:** Validate that the `AllViewer` policy forwards the required request headers, cookies, and query strings without causing unwanted origin behavior.
- **HTTPS to Origin:** The current VPC Origin is configured for HTTP-only origin communication. A future hardening phase can evaluate HTTPS from CloudFront to the origin and the associated certificate and listener requirements.
- **WAF Rule Tuning:** Review managed-rule behavior against application requests and adjust rule overrides only if testing demonstrates a need.
- **Monitoring and Logging:** Consider centralizing ALB/NLB access logs, CloudFront logs, WAF metrics, and ASG health information for operational troubleshooting.
- **Cost and Cleanup:** Confirm the team's deployment and teardown process before provisioning paid AWS resources, and remove lab resources when validation is complete.

---

**Eyad Mohammed Shaltoot | ONL5_ISS11_S1**  
*AWS Security Cloud Computing — DEPI / Rowad Masr*
