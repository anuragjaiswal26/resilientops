resource "aws_instance" "bastion" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  subnet_id                   = data.terraform_remote_state.network.outputs.public_subnet_ids[0]
  vpc_security_group_ids      = [data.terraform_remote_state.security.outputs.bastion_sg_id]
  key_name                    = "resilientops-bastion"
  associate_public_ip_address = true

  tags = {
    Name    = "resilientops-bastion"
    Project = "resilientops"
  }
}

output "bastion_public_ip" {
  value = aws_instance.bastion.public_ip
}
