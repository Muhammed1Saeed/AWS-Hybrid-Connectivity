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

  user_data = base64encode(replace(<<-EOF
#!/bin/bash
set -euxo pipefail
exec > >(tee /var/log/cybershield-bootstrap.log | logger -t user-data -s 2>/dev/console) 2>&1

dnf update -y
dnf install -y awscli python3 python3-pip unzip

mkdir -p /opt/cybershield
aws s3 cp "s3://${aws_s3_bucket.cybershield_deploy.bucket}/${aws_s3_object.cybershield_bundle.key}" /tmp/cyber-shield-app.zip --region us-east-1
unzip -oq /tmp/cyber-shield-app.zip -d /opt/cybershield
rm -f /tmp/cyber-shield-app.zip

python3 -m venv /opt/cybershield/venv
/opt/cybershield/venv/bin/pip install --upgrade pip
/opt/cybershield/venv/bin/pip install -r /opt/cybershield/requirements.txt

cat > /opt/cybershield/.env <<'ENVEOF'
PORT=80
HOST=0.0.0.0
APP_ENV=production
AWS_REGION=us-east-1
DB_ENGINE=mysql
DB_PORT=3306
ENVEOF
printf 'DB_HOST=%s\n' "${aws_db_instance.app_db.address}" >> /opt/cybershield/.env
printf 'DB_NAME=%s\n' "${aws_db_instance.app_db.db_name}" >> /opt/cybershield/.env
printf 'DB_USER=%s\n' "${aws_db_instance.app_db.username}" >> /opt/cybershield/.env
printf 'DB_PASSWORD=%s\n' "$(printf '%s' '${base64encode(var.db_password)}' | base64 -d)" >> /opt/cybershield/.env
chmod 600 /opt/cybershield/.env

# Initialize RDS schema once before starting Gunicorn workers
for attempt in $(seq 1 10); do
  if /opt/cybershield/venv/bin/python -c "import sys; sys.path.insert(0, '/opt/cybershield'); from dotenv import load_dotenv; load_dotenv('/opt/cybershield/.env'); import database; database.init_db()"; then
    break
  fi
  echo "Waiting for RDS MySQL readiness (attempt $attempt/10)..."
  sleep 6
done

cat > /etc/systemd/system/cybershield.service <<'SVCEOF'
[Unit]
Description=Cyber Shield Flask Application
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=/opt/cybershield
EnvironmentFile=/opt/cybershield/.env
ExecStart=/opt/cybershield/venv/bin/gunicorn --workers 2 --threads 2 --bind 0.0.0.0:80 --timeout 60 app:app
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
SVCEOF

systemctl daemon-reload
systemctl enable --now cybershield.service
EOF
  , "\r\n", "\n"))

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

  depends_on = [
aws_s3_object.cybershield_bundle,
aws_iam_role_policy.app_s3_deploy,
aws_db_instance.app_db,
aws_route.app_via_tgw,
aws_route.hub_tgw_internet,
aws_nat_gateway.hub-nat,
aws_ec2_transit_gateway_vpc_attachment.hub,
aws_ec2_transit_gateway_vpc_attachment.app,
aws_ec2_transit_gateway_route.default_to_hub
  ]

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
