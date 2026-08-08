terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket         = "resilientops-tfstate-784620263962"
    key            = "security/terraform.tfstate"
    region         = "ap-southeast-2"
    dynamodb_table = "resilientops-tfstate-lock"
    encrypt        = true
  }
}

provider "aws" {
  region = "ap-southeast-2"
}
