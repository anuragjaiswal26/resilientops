terraform {
  required_version = ">= 1.5" # Minimum Terraform version this config needs to run correctly
  required_providers {
    aws = {
      source  = "hashicorp/aws" # Use HashiCorp's official AWS provider plugin
      version = "~> 5.0"        # Any 5.x version — stay on major version 5, allow minor updates
    }
  }

  backend "s3" {
    bucket         = "resilientops-tfstate-784620263962" # Same shared state bucket from bootstrap
    key            = "eks/terraform.tfstate"             # This component's own file path inside that bucket
    region         = "ap-southeast-2"                    # Sydney region, matches everything else
    dynamodb_table = "resilientops-tfstate-lock"         # Prevents two applies running at once
    encrypt        = true                                # Encrypts the state file at rest
  }
}

provider "aws" {
  region = "ap-southeast-2" # All resources below get created in Sydney
}
