terraform {
  backend "s3" {
    bucket         = "princemaxi-terraform-state-bucket"
    key            = "eks/terraform.tfstate"
    region         = "eu-west-2"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}
