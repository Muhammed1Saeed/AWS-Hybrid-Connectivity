########################################################
# ALB Target Group - Spoke 1 Internal NLB
########################################################

resource "aws_lb_target_group" "hub_to_spoke1_nlb_tg" {
  name        = "hub-spoke1-nlb-tg"
  port        = 80
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = aws_vpc.hub.id

  health_check {
    enabled             = true
    protocol            = "HTTP"
    path                = "/"
    port                = "traffic-port"
    healthy_threshold   = 3
    unhealthy_threshold = 3
    interval            = 30
    timeout             = 6
    matcher             = "200-399"
  }

  tags = {
    Name = "hub-spoke1-nlb-tg"
  }
}
########################################################
# Register Internal NLB IPs in ALB Target Group
########################################################

resource "aws_lb_target_group_attachment" "hub_to_spoke1_nlb_a" {
  target_group_arn = aws_lb_target_group.hub_to_spoke1_nlb_tg.arn
  target_id        = "10.10.9.10"
  availability_zone       = "us-east-1a"
  port             = 80
}

resource "aws_lb_target_group_attachment" "hub_to_spoke1_nlb_b" {
  target_group_arn = aws_lb_target_group.hub_to_spoke1_nlb_tg.arn
  target_id        = "10.10.10.10"
  availability_zone       = "us-east-1b"
  port             = 80
}
########################################################
# CloudFront Origin-Facing Managed Prefix List
########################################################

data "aws_ec2_managed_prefix_list" "cloudfront_origin" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

########################################################
# Security Group for Internal ALB
########################################################

resource "aws_security_group" "hub_alb_sg" {
  name        = "hub-internal-alb-sg"
  description = "Allow HTTP traffic from CloudFront"
  vpc_id      = aws_vpc.hub.id

  ingress {
    description = "HTTP from CloudFront"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    prefix_list_ids = [
      data.aws_ec2_managed_prefix_list.cloudfront_origin.id
    ]
  }

  egress {
    description = "Allow outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "hub-internal-alb-sg"
  }
}
########################################################
# Internal Application Load Balancer - Hub
########################################################

resource "aws_lb" "hub_internal_alb" {
  name               = "hub-internal-alb"
  internal           = true
  load_balancer_type = "application"

  security_groups = [
    aws_security_group.hub_alb_sg.id
  ]

  subnets = [
    aws_subnet.hub-pvt-ALB-a.id,
    aws_subnet.hub-pvt-ALB-b.id
  ]

  enable_deletion_protection = false

  tags = {
    Name = "hub-internal-alb"
  }
}
########################################################
# Internal ALB Listener
########################################################

resource "aws_lb_listener" "hub_alb_http" {
  load_balancer_arn = aws_lb.hub_internal_alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.hub_to_spoke1_nlb_tg.arn
  }
}
########################################################
# CloudFront VPC Origin - Internal ALB
########################################################

resource "aws_cloudfront_vpc_origin" "hub_alb_origin" {
  vpc_origin_endpoint_config {
    name                   = "hub-internal-alb-origin"
    arn                    = aws_lb.hub_internal_alb.arn
    http_port              = 80
    https_port             = 443
    origin_protocol_policy = "http-only"

    origin_ssl_protocols {
      items    = ["TLSv1.2"]
      quantity = 1
    }
  }

  depends_on = [
    aws_lb_listener.hub_alb_http
  ]
}