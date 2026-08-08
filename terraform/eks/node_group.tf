resource "aws_eks_node_group" "main" {
  cluster_name    = aws_eks_cluster.main.name                                      # Attach this node group to the cluster we just created
  node_group_name = "resilientops-nodes"                                           # Friendly name for this group of workers
  node_role_arn   = aws_iam_role.eks_nodes.arn                                     # The worker IAM badge from Step 9
  subnet_ids      = data.terraform_remote_state.network.outputs.private_subnet_ids # Nodes live in PRIVATE subnets — hidden from the internet

  capacity_type  = "SPOT"       # Use discounted spare AWS capacity instead of full price
  instance_types = ["t3.small"] # Small, cheap instance size — enough for learning, not production load

  scaling_config {
    desired_size = 1 # Start with exactly 1 node
    max_size     = 1 # Never scale above 1 — keeps cost predictable
    min_size     = 1 # Never scale below 1 — Kubernetes needs at least one place to run pods
  }

  update_config {
    max_unavailable = 1 # During updates, allow 1 node to be briefly unavailable
  }

  # Wait until these IAM policies are actually attached before creating nodes,
  # otherwise nodes may fail to register with the cluster
  depends_on = [
    aws_iam_role_policy_attachment.eks_worker_node_policy,
    aws_iam_role_policy_attachment.eks_cni_policy,
    aws_iam_role_policy_attachment.eks_ecr_readonly,
  ]

  tags = {
    Project = "resilientops" # For filtering/billing visibility
  }
}

output "node_group_status" {
  value = aws_eks_node_group.main.status # Lets us quickly check if nodes are healthy without opening the console
}
