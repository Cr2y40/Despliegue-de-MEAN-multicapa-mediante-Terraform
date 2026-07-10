# Aprovisionamiento de llaves de acceso del laboratorio de forma segura
aws configure
# AWS Access Key ID: [INGRESA_AQUÍ_TU_ACCESS_KEY_DE_LABORATORIO]
# Secret Access Key: [INGRESA_AQUÍ_TU_SECRET_KEY_DE_LABORATORIO]
# Default region name: us-east-1

# 3.1: Escribir Archivos Base de la Raíz (C:\Proyecto-MEAN)
# 1. variables.tf
@'
variable "aws_region" {
  type    = string
  default = "us-east-1"
}
'@ | Out-File -FilePath .\variables.tf -Encoding utf8

# 2. main.tf
@'
provider "aws" {
  region = var.aws_region
}
module "vpc" {
  source = "./modules/vpc"
}
module "security" {
  source = "./modules/security"
  vpc_id = module.vpc.vpc_id
}
module "alb" {
  source             = "./modules/alb"
  vpc_id             = module.vpc.vpc_id
  public_subnets_ids = module.vpc.public_subnets_ids
  alb_sg_id          = module.security.alb_sg_id
  node_instances_ids = module.compute.node_instances_ids
}
module "compute" {
  source             = "./modules/compute"
  vpc_id             = module.vpc.vpc_id
  private_subnet_app = module.vpc.private_subnet_app_id
  private_subnet_db  = module.vpc.private_subnet_db_id
  node_sg_id         = module.security.node_sg_id
  mongo_sg_id        = module.security.mongo_sg_id
}
'@ | Out-File -FilePath .\main.tf -Encoding utf8

# 3. outputs.tf
@'
output "nodejs_public_ips" { value = module.compute.nodejs_public_ips }
output "nodejs_private_ips" { value = module.compute.nodejs_private_ips }
output "mongodb_private_ip" { value = module.compute.mongodb_private_ip }
output "alb_dns_name" { value = module.alb.alb_dns_name }
output "nat_gateway_public_ip" { value = module.vpc.nat_gateway_public_ip }
'@ | Out-File -FilePath .\outputs.tf -Encoding utf8

# Paso 3.2: Escribir Módulo de Red (modules/vpc)
@'
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
}
resource "aws_subnet" "pub_1" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"
}
resource "aws_subnet" "pub_2" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-east-1b"
}
resource "aws_subnet" "priv_app" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.3.0/24"
  availability_zone = "us-east-1a"
}
resource "aws_subnet" "priv_db" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.4.0/24"
  availability_zone = "us-east-1b"
}
resource "aws_internet_gateway" "igw" { 
  vpc_id = aws_vpc.main.id 
}
resource "aws_eip" "nat" { 
  domain = "vpc" 
}
resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.pub_1.id
}
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route { 
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id 
  }
}
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route { 
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id 
  }
}
resource "aws_route_table_association" "pub_1" {
  subnet_id      = aws_subnet.pub_1.id
  route_table_id = aws_route_table.public.id
}
resource "aws_route_table_association" "pub_2" {
  subnet_id      = aws_subnet.pub_2.id
  route_table_id = aws_route_table.public.id
}
resource "aws_route_table_association" "priv_app" {
  subnet_id      = aws_subnet.priv_app.id
  route_table_id = aws_route_table.private.id
}
resource "aws_route_table_association" "priv_db" {
  subnet_id      = aws_subnet.priv_db.id
  route_table_id = aws_route_table.private.id
}
'@ | Out-File -FilePath .\modules\vpc\main.tf -Encoding utf8

@'
output "vpc_id" { value = aws_vpc.main.id }
output "public_subnets_ids" { value = [aws_subnet.pub_1.id, aws_subnet.pub_2.id] }
output "private_subnet_app_id" { value = aws_subnet.priv_app.id }
output "private_subnet_db_id" { value = aws_subnet.priv_db.id }
output "nat_gateway_public_ip" { value = aws_eip.nat.public_ip }
'@ | Out-File -FilePath .\modules\vpc\outputs.tf -Encoding utf8

"" | Out-File -FilePath .\modules\vpc\variables.tf -Encoding utf8

# Paso 3.3 y 3.4: Escribir Módulos de Seguridad (modules/security) y Cómputo (modules/compute)
@'
variable "vpc_id" { type = string }
resource "aws_security_group" "alb" {
  name   = "mean-sg-alb"
  vpc_id = var.vpc_id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_security_group" "node" {
  name   = "mean-sg-node"
  vpc_id = var.vpc_id
  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_security_group" "mongo" {
  name   = "mean-sg-mongo"
  vpc_id = var.vpc_id
  ingress {
    from_port       = 27017
    to_port         = 27017
    protocol        = "tcp"
    security_groups = [aws_security_group.node.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
'@ | Out-File -FilePath .\modules\security\main.tf -Encoding utf8

@'
output "alb_sg_id" { value = aws_security_group.alb.id }
output "node_sg_id" { value = aws_security_group.node.id }
output "mongo_sg_id" { value = aws_security_group.mongo.id }
'@ | Out-File -FilePath .\modules\security\outputs.tf -Encoding utf8

"" | Out-File -FilePath .\modules\security\variables.tf -Encoding utf8

@'
variable "vpc_id" { type = string }
variable "private_subnet_app" { type = string }
variable "private_subnet_db" { type = string }
variable "node_sg_id" { type = string }
variable "mongo_sg_id" { type = string }
data "aws_ami" "ubuntu" {
  most_recent = true
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
  owners      = ["099720109477"]
}
resource "aws_instance" "node_app" {
  count                  = 2
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.micro"
  subnet_id              = var.private_subnet_app
  vpc_security_group_ids = [var.node_sg_id]
  tags                   = { Name = "mean-node-app-${count.index + 1}" }
}
resource "aws_instance" "mongodb" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.micro"
  subnet_id              = var.private_subnet_db
  vpc_security_group_ids = [var.mongo_sg_id]
  tags                   = { Name = "mean-mongodb" }
}
'@ | Out-File -FilePath .\modules\compute\main.tf -Encoding utf8

@'
output "node_instances_ids" { value = aws_instance.node_app[*].id }
output "nodejs_public_ips" { value = aws_instance.node_app[*].public_ip }
output "nodejs_private_ips" { value = aws_instance.node_app[*].private_ip }
output "mongodb_private_ip" { value = aws_instance.mongodb.private_ip }
'@ | Out-File -FilePath .\modules\compute\outputs.tf -Encoding utf8

"" | Out-File -FilePath .\modules\compute\variables.tf -Encoding utf8

# Paso 3.5: Escribir Módulo del Balanceador (modules/alb)
@'
variable "vpc_id" { type = string }
variable "public_subnets_ids" { type = list(string) }
variable "alb_sg_id" { type = string }
variable "node_instances_ids" { type = list(string) }
resource "aws_lb" "alb" {
  name               = "mean-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.alb_sg_id]
  subnets            = var.public_subnets_ids
}
resource "aws_lb_target_group" "tg" {
  name     = "mean-node-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id
  health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.alb.arn
  port              = "80"
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg.arn
  }
}
resource "aws_lb_target_group_attachment" "app" {
  count            = length(var.node_instances_ids)
  target_group_arn = aws_lb_target_group.tg.arn
  target_id        = var.node_instances_ids[count.index]
  port             = 80
}
'@ | Out-File -FilePath .\modules\alb\main.tf -Encoding utf8

@'
output "alb_dns_name" { 
  value = aws_lb.alb.dns_name 
}
'@ | Out-File -FilePath .\modules\alb\outputs.tf -Encoding utf8

"" | Out-File -FilePath .\modules\alb\variables.tf -Encoding utf8