# ---------- Role for the EKS control plane itself ----------
resource "aws_iam_role" "eks_cluster" {
  name = "resilientops-eks-cluster-role" # Friendly name shown in the AWS console

  # "Trust policy" — decides WHO is allowed to wear this badge
  assume_role_policy = jsonencode({
    Version = "2012-10-17" # Fixed AWS policy language version, always this value
    Statement = [{
      Effect = "Allow" # This statement grants (not denies) permission
      Principal = {
        Service = "eks.amazonaws.com" # Only the EKS service can assume this role — not people, not other services
      }
      Action = "sts:AssumeRole" # The specific action being allowed: "become this role"
    }]
  })

  tags = {
    Project = "resilientops" # Lets you filter/find this resource easily later
  }
}

resource "aws_iam_role_policy_attachment" "eks_cluster_policy" {
  role       = aws_iam_role.eks_cluster.name                    # Attach this permission to the role above
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy" # AWS-managed policy: "what an EKS control plane needs to do"
}

# ---------- Role for the worker nodes (EC2 instances in the node group) ----------
resource "aws_iam_role" "eks_nodes" {
  name = "resilientops-eks-nodes-role" # Friendly name for the node role

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com" # Only EC2 instances can assume this role
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = {
    Project = "resilientops"
  }
}

# Lets nodes register with the cluster and handle basic node operations
resource "aws_iam_role_policy_attachment" "eks_worker_node_policy" {
  role       = aws_iam_role.eks_nodes.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

# Lets the networking plugin (VPC CNI) assign real AWS IP addresses to individual pods
resource "aws_iam_role_policy_attachment" "eks_cni_policy" {
  role       = aws_iam_role.eks_nodes.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

# Lets nodes download (pull) container images from AWS's container registry (ECR)
resource "aws_iam_role_policy_attachment" "eks_ecr_readonly" {
  role       = aws_iam_role.eks_nodes.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

# Lets nodes send metrics and logs to CloudWatch (needed for Container Insights)
resource "aws_iam_role_policy_attachment" "eks_cloudwatch_policy" {
  role       = aws_iam_role.eks_nodes.name                           # Attach to the same worker node role from Step 9
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy" # AWS-managed policy: permission to publish metrics/logs to CloudWatch
}
