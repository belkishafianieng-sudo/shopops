output "jenkins_url" {
  value = "http://${aws_instance.jenkins.public_ip}:8080"
}

output "jenkins_instance_id" {
  value = aws_instance.jenkins.id
}

output "ecr_registry" {
  value = "${data.aws_caller_identity.me.account_id}.dkr.ecr.${var.region}.amazonaws.com"
}

output "incidents_bucket" {
  value = data.aws_s3_bucket.incidents.bucket
}
