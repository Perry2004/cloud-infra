resource "aws_lightsail_instance" "cli_proxy_api" {
  name              = var.instance_name
  availability_zone = var.availability_zone
  blueprint_id      = var.lightsail_blueprint
  bundle_id         = var.lightsail_bundle
  ip_address_type   = "dualstack"

  tags = {
    Name = var.instance_name
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_lightsail_static_ip" "proxy" {
  name = var.static_ip_name
}

resource "aws_lightsail_static_ip_attachment" "proxy" {
  static_ip_name = aws_lightsail_static_ip.proxy.name
  instance_name  = aws_lightsail_instance.cli_proxy_api.name
}

resource "aws_lightsail_instance_public_ports" "proxy" {
  instance_name = aws_lightsail_instance.cli_proxy_api.name

  port_info {
    protocol   = "tcp"
    from_port  = 22
    to_port    = 22
    cidrs      = ["0.0.0.0/0"]
    ipv6_cidrs = ["::/0"]
  }

  port_info {
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidrs      = ["0.0.0.0/0"]
    ipv6_cidrs = ["::/0"]
  }

  port_info {
    protocol   = "tcp"
    from_port  = 443
    to_port    = 443
    cidrs      = ["0.0.0.0/0"]
    ipv6_cidrs = ["::/0"]
  }
}

resource "aws_route53_record" "origin_ipv4" {
  zone_id = var.route53_hosted_zone
  name    = var.hostname
  type    = "A"
  ttl     = 60
  records = [aws_lightsail_static_ip.proxy.ip_address]
}

resource "aws_route53_record" "origin_ipv6" {
  zone_id = var.route53_hosted_zone
  name    = var.hostname
  type    = "AAAA"
  ttl     = 60
  records = [aws_lightsail_instance.cli_proxy_api.ipv6_addresses[0]]
}
