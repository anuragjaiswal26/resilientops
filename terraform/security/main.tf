resource "aws_security_group" "bastion" {
  name        = "resilientops-bastion-sg"
  description = "Allows SSH only from my IP"
  vpc_id      = data.terraform_remote_state.network.outputs.vpc_id

  ingress {
    description = "SSH from my home IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["115.70.62.14/32"]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "resilientops-bastion-sg"
    Project = "resilientops"
  }
}

resource "aws_security_group" "eks_nodes" {
  name        = "resilientops-eks-nodes-sg"
  description = "SG for EKS worker nodes"
  vpc_id      = data.terraform_remote_state.network.outputs.vpc_id

  # Node-to-node communication (required for pod networking, kubelet, etc.)
  ingress {
    description = "Node to node"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }

  # Allow SSH from bastion only, not from the internet
  ingress {
    description     = "SSH from bastion"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion.id]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name                                          = "resilientops-eks-nodes-sg"
    Project                                       = "resilientops"
    "kubernetes.io/cluster/resilientops-cluster"  = "owned"
  }
}
