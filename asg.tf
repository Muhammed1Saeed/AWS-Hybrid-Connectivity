########################################################
# Amazon Linux 2023 AMI for Auto Scaling instances
########################################################

data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

variable "app_key_name" {
  description = "Name of the existing EC2 Key Pair used for ASG application instances in us-east-1"
  type        = string
  default     = "another-key"
}

data "aws_key_pair" "app" {
  key_name = var.app_key_name
}

########################################################
# Security Group for Auto Scaling Application Instances
########################################################

resource "aws_security_group" "asg_app_sg" {
  name        = "spoke1-asg-app-sg"
  description = "Allow HTTP from Internal NLB, and SSH and ICMP from Hub and On-Premises VPCs"
  vpc_id      = aws_vpc.spoke1.id

  ingress {
    description     = "HTTP from Internal NLB"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.spoke1_nlb_sg.id]
  }

  ingress {
    description = "SSH from Hub and On-Premises VPCs"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.hub.cidr_block, aws_vpc.on-prem.cidr_block]
  }

  ingress {
    description = "ICMP from Hub and On-Premises VPCs"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [aws_vpc.hub.cidr_block, aws_vpc.on-prem.cidr_block]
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
  image_id      = data.aws_ami.amazon_linux_2023.id
  instance_type = "t3.micro"
  key_name      = data.aws_key_pair.app.key_name

  vpc_security_group_ids = [
    aws_security_group.asg_app_sg.id
  ]

  user_data = base64encode(<<-EOF
    #!/bin/bash
    set -euo pipefail

    dnf update -y
    dnf install -y httpd php php-mysqlnd mariadb105
    systemctl enable --now httpd

    cat <<'EOPHP' > /var/www/html/index.php
    <?php
    $host = "${aws_db_instance.app_db.address}";
    $user = "${aws_db_instance.app_db.username}";
    $pass = "${var.db_password}";
    $db   = "${aws_db_instance.app_db.db_name}";

    echo "<h1>Hybrid AWS Architecture - App Tier</h1>";
    echo "<p>Server Hostname: " . gethostname() . "</p>";
    echo "<p>RDS Endpoint: " . $host . "</p>";

    $conn = @new mysqli($host, $user, $pass, $db);
    if ($conn->connect_error) {
        echo "<h3 style='color:red;'>Database Connection Failed: " . $conn->connect_error . "</h3>";
    } else {
        echo "<h3 style='color:green;'>SUCCESS: Connected to RDS MySQL Database!</h3>";
    }
    ?>
    EOPHP
    EOF
  )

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

  instance_refresh {
    strategy = "Rolling"

    preferences {
      min_healthy_percentage = 50
      instance_warmup        = 300
    }
  }

  launch_template {
    id      = aws_launch_template.spoke1_app.id
    version = aws_launch_template.spoke1_app.latest_version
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
