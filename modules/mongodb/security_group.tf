resource "aws_security_group" "this" {
  name        = "${var.name}-mongodb"
  description = "mongodb instances"
  vpc_id      = var.vpc_id

  tags = merge(
    {
      Name = "${var.name}-mongodb"
    },
    var.tags
  )
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.this.id
  description       = "ingress SSH traffic from nexpose scanner"
  cidr_ipv4         = var.scanner_cidr # nexpose scanner IP
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_ingress_rule" "mongo" {
  security_group_id = aws_security_group.this.id
  description       = "ingress traffic from vpc on mongo port"
  cidr_ipv4         = var.vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 27017
  to_port           = 27017
}

resource "aws_vpc_security_group_egress_rule" "mongo" {
  security_group_id            = aws_security_group.this.id
  description                  = "allow mongo instances to communicate with eachother"
  referenced_security_group_id = aws_security_group.this.id
  ip_protocol                  = "tcp"
  from_port                    = 27017
  to_port                      = 27017
}

resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.this.id
  description       = "HTTPS egress for SSM agent"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}