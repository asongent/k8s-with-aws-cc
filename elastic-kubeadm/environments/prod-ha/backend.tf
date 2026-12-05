terraform {
  backend "s3" {
    bucket       = "wisdom.com"
    key          = "prod-ha/kubeadm/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
  }
}
