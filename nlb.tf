########################################################
# Target Group for Internal NLB
########################################################

resource "aws_lb_target_group" "spoke1_app_tg" {
  name        = "spoke1-app-tg"
  port        = 80
  protocol    = "TCP"
  target_type = "instance"
  vpc_id      = aws_vpc.spoke1.id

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
    Name = "spoke1-app-tg"
  }
}
########################################################
# Internal Network Load Balancer - Spoke 1
########################################################

resource "aws_lb" "spoke1_internal_nlb" {
  name               = "spoke1-internal-nlb"
  internal           = true
  load_balancer_type = "network"

  security_groups = [
    aws_security_group.spoke1_nlb_sg.id
  ]

  subnet_mapping {
    subnet_id            = aws_subnet.spoke1-nlb-a.id
    private_ipv4_address = "10.10.9.10"
  }

  subnet_mapping {
    subnet_id            = aws_subnet.spoke1-nlb-b.id
    private_ipv4_address = "10.10.10.10"
  }

  enable_cross_zone_load_balancing = true

  tags = {
    Name = "spoke1-internal-nlb"
  }
}
########################################################
# NLB Listener - HTTP
########################################################

resource "aws_lb_listener" "spoke1_nlb_http" {
  load_balancer_arn = aws_lb.spoke1_internal_nlb.arn
  port              = 80
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.spoke1_app_tg.arn
  }
}