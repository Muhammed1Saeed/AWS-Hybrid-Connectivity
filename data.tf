########################################################
# RDS Subnet Group & MySQL Instance
########################################################

resource "aws_db_subnet_group" "spoke1_db_subnet_group" {
  name = "spoke1-db-subnet-group"
  subnet_ids = [
    aws_subnet.spoke1-DB-a.id,
    aws_subnet.spoke1-DB-b.id
  ]

  tags = {
    Name = "spoke1-db-subnet-group"
  }
}

resource "aws_db_instance" "app_db" {
  identifier        = "spoke1-mysql-db"
  engine            = "mysql"
  engine_version    = "8.0"
  instance_class    = "db.t3.micro"
  allocated_storage = 20
  storage_type      = "gp3"

  db_name  = "appdb"
  username = "admin"
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.spoke1_db_subnet_group.name
  vpc_security_group_ids = [aws_security_group.db_sg.id]

  publicly_accessible = false
  skip_final_snapshot = true
  multi_az            = false

  tags = {
    Name = "spoke1-rds-mysql"
  }
}

output "rds_endpoint" {
  description = "RDS MySQL Endpoint"
  value       = aws_db_instance.app_db.endpoint
}

variable "db_password" {
  description = "Master password for RDS MySQL"
  type        = string
  sensitive   = true
  default     = "TempPass12345!"
}