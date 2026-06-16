resource "random_password" "mongo" {
  length      = 32
  special     = false
  min_lower   = 1
  min_numeric = 1
  min_upper   = 1
}

resource "aws_instance" "this" {
  count = var.instance_count

  ami                         = var.instance_ami
  instance_type               = var.instance_type
  iam_instance_profile        = aws_iam_instance_profile.this.name
  vpc_security_group_ids      = [aws_security_group.this.id]
  subnet_id                   = element(var.subnets, count.index % var.instance_count)
  associate_public_ip_address = false
  ebs_optimized               = true

  root_block_device {
    delete_on_termination = true
    volume_size           = 32
    volume_type           = "gp3"
    encrypted             = true
    kms_key_id            = var.kms_key_id

    tags = merge(
      var.tags,
      {
        "Name"  = "${var.name}-mongodb-${count.index}-root"
        "label" = "${var.name}-mongodb-${count.index}-root"
      }
    )
  }

  user_data = templatefile("${path.module}/mongod_setup.tftpl", {
    domain                    = var.domain_name
    instance                  = count.index
    instance_count            = var.instance_count
    mongodb_certificate       = aws_acmpca_certificate.this[count.index].certificate
    mongodb_certificate_chain = aws_acmpca_certificate.this[count.index].certificate_chain
    mongodb_private_key       = tls_private_key.this[count.index].private_key_pem
    mongodb_user              = "pcs-mongodb"
    mongodb_password          = random_password.mongo.result
    additional_user_data      = var.additional_ec2_user_data
  })

  tags = merge(
    var.tags,
    {
      "Name"  = "${var.name}-mongodb-${count.index}"
      "label" = "${var.name}-mongodb-${count.index}"
    }
  )
}

resource "aws_ebs_volume" "data" {
  count = var.instance_count

  availability_zone = element(var.azs, count.index % var.instance_count)
  type              = "gp3"
  size              = var.data_disk_size
  iops              = 3072
  encrypted         = true

  tags = merge(
    var.tags,
    {
      "Name" = "${var.name}-mongodb-${count.index}-data"
    }
  )
}

resource "aws_volume_attachment" "data" {
  count = var.instance_count

  device_name  = "/dev/sdg"
  skip_destroy = false
  volume_id    = aws_ebs_volume.data.*.id[count.index]
  instance_id  = aws_instance.this.*.id[count.index]
}
