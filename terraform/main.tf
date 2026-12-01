# terraform/main.tf — ShopOps pour AWS Academy Learner Lab (LabRole, sans NAT Gateway)
terraform {
  required_version = ">= 1.5"

  required_providers {
    aws     = { source = "hashicorp/aws", version = "~> 5.0" }
    archive = { source = "hashicorp/archive", version = "~> 2.4" }
  }

  # le nom du bucket est donné au moment de "terraform init"
  backend "s3" {
    key            = "shopops/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "shopops-tf-lock"
  }
}

provider "aws" {
  region = var.region
}

data "aws_caller_identity" "me" {}

data "aws_iam_role" "lab_role" {
  name = "LabRole"
}

# ---------- ECR : un dépôt par microservice ----------
resource "aws_ecr_repository" "retail" {
  for_each     = toset(["ui", "catalog", "cart", "orders", "checkout"])
  name         = "retail-${each.key}"
  force_delete = true
}

# ---------- DynamoDB ----------
resource "aws_dynamodb_table" "carts" {
  name         = "shopops-carts"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  attribute {
    name = "customerId"
    type = "S"
  }

  global_secondary_index {
    name            = "idx_global_customerId"
    hash_key        = "customerId"
    range_key       = "id"
    projection_type = "ALL"
  }
}

resource "aws_dynamodb_table" "incidents" {
  name         = "shopops-incidents"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}

# ---------- EKS ----------
resource "aws_eks_cluster" "shopops" {
  name     = "eks-shopops"
  role_arn = data.aws_iam_role.lab_role.arn
  version  = var.k8s_version

  vpc_config {
    subnet_ids             = aws_subnet.public[*].id
    endpoint_public_access = true
  }

  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }

  depends_on = [aws_route_table_association.public]
}

# Permet aux pods de lire les identifiants LabRole du noeud (hop limit 2)
resource "aws_launch_template" "workers" {
  name_prefix = "shopops-workers-"

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
}

resource "aws_eks_node_group" "workers" {
  cluster_name    = aws_eks_cluster.shopops.name
  node_group_name = "shopops-workers"
  node_role_arn   = data.aws_iam_role.lab_role.arn
  subnet_ids      = aws_subnet.public[*].id
  instance_types  = ["t3.medium"]
  ami_type        = "AL2023_x86_64_STANDARD"

  launch_template {
    id      = aws_launch_template.workers.id
    version = aws_launch_template.workers.latest_version
  }

  scaling_config {
    desired_size = 2
    max_size     = 3
    min_size     = 1
  }
}

resource "aws_eks_addon" "ebs_csi" {
  cluster_name = aws_eks_cluster.shopops.name
  addon_name   = "aws-ebs-csi-driver"
  depends_on   = [aws_eks_node_group.workers]
}