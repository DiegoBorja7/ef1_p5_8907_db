#Evaluacion Sumativa 1 - BORJA DIEGO

# Configuración del proveedor de AWS
provider "aws" {
  region = "us-east-1"
}

#Creamos el security group para las instancias EC2
resource "aws_security_group" "mi-sg-instancias-examen-db" {
  name        = "mi-security-group-instancias"
  description = "SG para las instancias"
  vpc_id      = "vpc-0e98e541547cc6d96"
}

#Creamos el security group para el ELB
resource "aws_security_group" "mi-sg-elb-examen-db" {
  name        = "mi-security-group-elb"
  description = "SG para el ELB"
  vpc_id      = "vpc-0e98e541547cc6d96"
}

#Reglas SG EC2
#Entrada
#Entrada HTTP desde el ELB
resource "aws_vpc_security_group_ingress_rule" "regla-entrada-instancias-http" {
  security_group_id            = aws_security_group.mi-sg-instancias-examen-db.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.mi-sg-elb-examen-db.id
}
#Entrada SSH
resource "aws_vpc_security_group_ingress_rule" "regla-entrada-instancias-ssh" {
  security_group_id = aws_security_group.mi-sg-elb-examen-db.id
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = "0.0.0.0/0"
}

#Salida
#Salida a internet
resource "aws_vpc_security_group_egress_rule" "regla-salida-instancias-internet" {
  security_group_id = aws_security_group.mi-sg-instancias-examen-db.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

#Reglas SG ELB
#Entrada
#Entrada HTTP 
resource "aws_vpc_security_group_ingress_rule" "regla-entrada-elb-http" {
  security_group_id = aws_security_group.mi-sg-elb-examen-db.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

#Salida
#Salida HTTP hacia las instancias
resource "aws_vpc_security_group_egress_rule" "regla-salida-elb-http" {
  security_group_id            = aws_security_group.mi-sg-elb-examen-db.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.mi-sg-instancias-examen-db.id
}

#Crear el ALB
resource "aws_lb" "mi-alb-examen-db" {
  name               = "mi-alb-examen"
  internal           = false
  load_balancer_type = "application"
  ip_address_type    = "ipv4"
  security_groups    = [aws_security_group.mi-sg-elb-examen-db.id]
  subnets            = ["subnet-0898b1ee34ac81200", "subnet-0b2b65eca4fa11174", "subnet-0e1e83484610a2481", "subnet-08e31cc812c6f1e01", "subnet-0ccdf2f46069909a1", "subnet-00cc9a233db840a8b"]
  tags = {
    Name = "mi-alb-examen"
  }
}

#Crear el target group
resource "aws_lb_target_group" "mi-target-group-examen-db" {
  name                          = "mi-target-group-examen"
  port                          = 80
  protocol                      = "HTTP"
  protocol_version              = "HTTP1"
  target_type                   = "instance"
  vpc_id                        = "vpc-0e98e541547cc6d96"
  load_balancing_algorithm_type = "round_robin"

  health_check {
    enabled             = true
    protocol            = "HTTP"
    port                = 80
    path                = "/health.html"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200"
  }

  tags = {
    Name = "mi-target-group-examen"
  }
}

#Asociar al target group
resource "aws_lb_target_group_attachment" "mi-target-group-attachment" {
  count            = 3
  target_group_arn = aws_lb_target_group.mi-target-group-examen-db.arn
  target_id        = aws_instance.mi-instancia-examen-db[count.index].id
  port             = 80
}

#Crear el listener
resource "aws_lb_listener" "mi-listener-examen" {
  load_balancer_arn = aws_lb.mi-alb-examen-db.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.mi-target-group-examen-db.arn
  }
}

#Creación de instancias EC2
resource "aws_instance" "mi-instancia-examen-db" {
  count                  = 3
  ami                    = "ami-0c230065b91270bc6"
  instance_type          = "t2.micro"
  key_name               = "mi-primera-llaves-db"
  vpc_security_group_ids = [aws_security_group.mi-sg-instancias-examen-db.id]
  tags = {
    Name = "examen-instancia-${count.index + 1}"
  }
  user_data = <<-EOF
    #!/bin/bash
    set -e

    dnf install -y httpd git

    rm -rf /tmp/aplicacion
    git clone https://github.com/edison-89/app-web-cloud.git /tmp/aplicacion
    cp -r /tmp/aplicacion/. /var/www/html/

    sed -i "s/HOSTNAME/$(hostname)/g" /var/www/html/index.html

    systemctl enable httpd
    systemctl start httpd


    if [ -f /var/www/html/index.html ]; then
      echo "OK" > /var/www/html/health.html
    fi
  EOF
}