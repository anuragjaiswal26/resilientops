resource "aws_eks_cluster" "main" {
  name     = "resilientops-cluster"       # The cluster's name — you'll reference this everywhere later (kubectl, AWS console)
  role_arn = aws_iam_role.eks_cluster.arn # Attach the "control plane" IAM badge we created in Step 9
  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP" # Support both old and new access methods
    bootstrap_cluster_creator_admin_permissions = true                 # Explicitly keep this — prevents Terraform thinking we want to remove it, which was what forced the risky replacement
  }

  vpc_config {
    subnet_ids = concat(
      data.terraform_remote_state.network.outputs.private_subnet_ids, # Nodes will live here — hidden from the internet
      data.terraform_remote_state.network.outputs.public_subnet_ids   # EKS also wants public subnets listed, for the API's public endpoint routing
    )
    endpoint_public_access  = true                # Lets you run kubectl from your laptop over the internet
    endpoint_private_access = true                # Lets nodes inside the VPC reach the API without leaving the VPC
    public_access_cidrs     = ["115.70.62.14/32"] # Only YOUR home IP can reach the public API endpoint — same idea as the SSH rule
  }

  tags = {
    Project = "resilientops" # For easy filtering in the console/billing
  }

  # Terraform must wait until the IAM policy is actually attached before creating the cluster,
  # otherwise AWS may reject the request because the role isn't fully "ready" yet
  depends_on = [aws_iam_role_policy_attachment.eks_cluster_policy]
}

output "cluster_name" {
  value = aws_eks_cluster.main.name # So other Terraform files (like the node group) can reference it
}

output "cluster_endpoint" {
  value = aws_eks_cluster.main.endpoint # The API address kubectl will talk to
}

output "cluster_certificate_authority" {
  value = aws_eks_cluster.main.certificate_authority[0].data # Needed by kubectl to trust/verify the cluster's identity
}
