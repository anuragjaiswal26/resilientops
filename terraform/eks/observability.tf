resource "aws_eks_addon" "cloudwatch_observability" {
  cluster_name = aws_eks_cluster.main.name         # Attach this addon to our cluster
  addon_name   = "amazon-cloudwatch-observability" # The specific AWS-managed addon that installs the CloudWatch agent + collects Container Insights metrics

  # Wait until the node group exists — the addon needs somewhere to actually run
  depends_on = [
    aws_eks_node_group.main,
    aws_iam_role_policy_attachment.eks_cloudwatch_policy,
  ]
}
