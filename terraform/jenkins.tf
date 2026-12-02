locals {
  # Serveurs des webhooks GitHub (voir https://api.github.com/meta, clé "hooks")
    github_hooks = ["9.234.106.48/28", "9.234.98.160/28", "9.234.98.176/28", "192.30.252.0/22", "185.199.108.0/22", "140.82.112.0/20", "143.55.64.0/20"]
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

resource "aws_security_group" "jenkins" {
  name        = "shopops-jenkins-sg"
  description = "Jenkins : mon PC, webhooks GitHub et SSH navigateur seulement"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Jenkins UI depuis mon PC + webhooks GitHub"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = concat([var.my_ip], local.github_hooks)
  }

  ingress {
    description = "EC2 Instance Connect (SSH navigateur, us-east-1)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["18.206.107.24/29"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "jenkins" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = "t3.small"
  subnet_id                   = aws_subnet.public[0].id
  vpc_security_group_ids      = [aws_security_group.jenkins.id]
  iam_instance_profile        = "LabInstanceProfile"
  associate_public_ip_address = true
  user_data                   = replace(file("${path.module}/jenkins-userdata.sh"), "\r", "")

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }

  tags = { Name = "shopops-jenkins" }
}