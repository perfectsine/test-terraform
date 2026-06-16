resource "aws_route53_record" "this" {
  count = var.instance_count

  zone_id = var.dns_zone_id
  name    = "mongodb-${count.index}"
  type    = "A"
  ttl     = "300"
  records = [aws_instance.this.*.private_ip[count.index]]
}

resource "aws_route53_record" "mongo_dns_seed" {
  zone_id    = var.dns_zone_id
  name       = "_mongodb._tcp.mongodb"
  ttl        = 60
  type       = "SRV"

  records = [
    "0 0 27017 ${aws_route53_record.this[0].fqdn}",
    "0 0 27017 ${aws_route53_record.this[1].fqdn}",
    "0 0 27017 ${aws_route53_record.this[2].fqdn}",
  ]
}

resource "aws_route53_record" "mongo_dns_seed_rs" {
  zone_id = var.dns_zone_id
  name    = "mongodb"
  records = [
    "authSource=admin&replicaSet=rs0",
  ]
  type = "TXT"
  ttl  = 60
}
