terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "ap-southeast-2"
}

# S3 bucket to hold Terraform state files for the rest of the project
resource "aws_s3_bucket" "tf_state" {
  bucket = "resilientops-tfstate-${data.aws_caller_identity.current.account_id}"

  # Prevents accidental deletion via terraform destroy of THIS bucket specifically
  lifecycle {
    prevent_destroy = true
  }
}

data "aws_caller_identity" "current" {}

# Versioning means if state ever gets overwritten badly, you can roll back
resource "aws_s3_bucket_versioning" "tf_state" {
  bucket = aws_s3_bucket.tf_state.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Encrypt state at rest — state files can contain sensitive values
resource "aws_s3_bucket_server_side_encryption_configuration" "tf_state" {
  bucket = aws_s3_bucket.tf_state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Block all public access to the state bucket
resource "aws_s3_bucket_public_access_block" "tf_state" {
  bucket                  = aws_s3_bucket.tf_state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# DynamoDB table for state locking
resource "aws_dynamodb_table" "tf_lock" {
  name         = "resilientops-tfstate-lock"
  billing_mode = "PAY_PER_REQUEST"  # no fixed cost — you only pay per request, and this gets almost none
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }
}

output "state_bucket_name" {
  value = aws_s3_bucket.tf_state.bucket
}