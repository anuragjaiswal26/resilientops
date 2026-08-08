data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "resilientops-tfstate-784620263962"
    key    = "network/terraform.tfstate"
    region = "ap-southeast-2"
  }
}

data "terraform_remote_state" "security" {
  backend = "s3"
  config = {
    bucket = "resilientops-tfstate-784620263962"
    key    = "security/terraform.tfstate"
    region = "ap-southeast-2"
  }
}

# Latest Amazon Linux 2023 AMI, looked up dynamically instead of hardcoding an AMI ID
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}
