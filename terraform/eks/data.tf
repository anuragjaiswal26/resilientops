data "terraform_remote_state" "network" {
  backend = "s3" # Read state from S3, same as where we write our own state
  config = {
    bucket = "resilientops-tfstate-784620263962" # Same state bucket
    key    = "network/terraform.tfstate"         # But this time, the NETWORK component's saved state file
    region = "ap-southeast-2"
  }
}
