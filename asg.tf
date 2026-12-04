########################################################
# Security Group for Auto Scaling Application Instances
########################################################

resource "aws_security_group" "asg_app_sg" {
  name        = "spoke1-asg-app-sg"
  description = "Allow HTTP traffic from Internal NLB only"
  vpc_id      = aws_vpc.spoke1.id

  ingress {
    description     = "HTTP from Internal NLB"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.spoke1_nlb_sg.id]
  }

  egress {
    description = "Allow outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "spoke1-asg-app-sg"
  }
}
########################################################
# Launch Template for Application Auto Scaling
########################################################

resource "aws_launch_template" "spoke1_app" {
  name_prefix   = "spoke1-app-"
  image_id      = "ami-04168d7eebf5a4968"
  instance_type = "t3.micro"

  vpc_security_group_ids = [
    aws_security_group.asg_app_sg.id
  ]

  iam_instance_profile {
    name = aws_iam_instance_profile.app_profile.name
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name = "spoke1-asg-app"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}
########################################################
# Auto Scaling Group - Spoke 1
########################################################

resource "aws_autoscaling_group" "spoke1_app_asg" {
  name             = "spoke1-app-asg"
  min_size         = 2
  desired_capacity = 2
  max_size         = 3

  vpc_zone_identifier = [
    aws_subnet.spoke1-app-a.id,
    aws_subnet.spoke1-app-b.id
  ]

  target_group_arns = [
    aws_lb_target_group.spoke1_app_tg.arn
  ]

  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.spoke1_app.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "spoke1-asg-app"
    propagate_at_launch = true
  }
}
########################################################
# Auto Scaling - CPU Target Tracking Policy
########################################################

resource "aws_autoscaling_policy" "spoke1_app_cpu_scaling" {
  name                   = "spoke1-app-cpu-scaling"
  policy_type            = "TargetTrackingScaling"
  autoscaling_group_name = aws_autoscaling_group.spoke1_app_asg.name

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 50.0
  }
}
