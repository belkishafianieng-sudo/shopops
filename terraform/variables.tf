variable "region" {
  type    = string
  default = "us-east-1"
}

variable "k8s_version" {
  type    = string
  default = "1.35"
}

variable "my_ip" {
  type        = string
  description = "Ton IP publique au format CIDR, par exemple 41.200.10.5/32"
}