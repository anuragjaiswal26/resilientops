data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "resilientops-tfstate-784620263962"
    key    = "network/terraform.tfstate"
    region = "ap-southeast-2"
  }
}
