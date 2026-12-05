
terraform {
  backend "s3" {
    bucket  = "wisdom.com"
    key     = "prod-ha/rke2/terraform.tfstate"
    region  = "us-east-2"
    encrypt = true
  }
}