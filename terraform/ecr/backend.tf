terraform {
  required_version = ">= 1.5" # Minimum Terraform version required
  required_providers {
    aws = {
      source  = "hashicorp/aws" # Official AWS provider plugin
      version = "~> 5.0"        # Any 5.x version
    }
  }

  backend "s3" {
    bucket         = "resilientops-tfstate-784620263962" # Same shared state bucket
    key            = "ecr/terraform.tfstate"             # This component's own state file
    region         = "ap-southeast-2"
    dynamodb_table = "resilientops-tfstate-lock"
    encrypt        = true
  }
}

provider "aws" {
  region = "ap-southeast-2" # Sydney region, same as everything else
}
