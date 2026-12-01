########################################################
# App Tier EC2 Instances (AZ-a & AZ-b)
########################################################

# Fetch the latest Amazon Linux 2023 AMI
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

locals {
  app_subnets = {
    "a" = aws_subnet.spoke1-app-a.id
    "b" = aws_subnet.spoke1-app-b.id
  }
}

resource "aws_instance" "app_server" {
  for_each = local.app_subnets

  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = "t3.micro"
  key_name               = "another-key"
  subnet_id              = each.value
  vpc_security_group_ids = [aws_security_group.app_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.app_profile.name

  # Ensure RDS database is provisioned before passing its endpoint to user_data
  depends_on = [aws_db_instance.app_db]

  user_data = <<-EOF
              #!/bin/bash
              dnf update -y
              dnf install -y httpd php php-mysqlnd mariadb105
              systemctl start httpd
              systemctl enable httpd

              # Deploy PHP test page to verify RDS MySQL connectivity
              cat << 'EOPHP' > /var/www/html/index.php
              <?php
              $host = "${aws_db_instance.app_db.address}";
              $user = "${aws_db_instance.app_db.username}";
              $pass = "${var.db_password}";
              $db   = "${aws_db_instance.app_db.db_name}";

              echo "<h1>Hybrid AWS Architecture - App Tier (AZ-${each.key})</h1>";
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

  tags = {
    Name = "spoke1-app-ec2-${each.key}"
  }
}

########################################################
# Outputs
########################################################

output "app_instance_ids" {
  description = "IDs of the App EC2 instances for ALB Target Group attachment"
  value       = { for k, v in aws_instance.app_server : k => v.id }
}

output "rds_endpoint" {
  description = "RDS MySQL Endpoint"
  value       = aws_db_instance.app_db.endpoint
}