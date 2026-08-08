# ---------- IAM role the Lambda function will "wear" when it runs ----------
resource "aws_iam_role" "remediation_lambda" {
  name = "resilientops-remediation-lambda-role" # Friendly name for this role

  # Trust policy: only the Lambda SERVICE is allowed to assume this role
  assume_role_policy = jsonencode({
    Version = "2012-10-17" # Fixed AWS policy language version
    Statement = [{
      Effect = "Allow" # Grant (not deny) permission
      Principal = {
        Service = "lambda.amazonaws.com" # Only AWS Lambda can assume this role
      }
      Action = "sts:AssumeRole" # The action being allowed: "become this role"
    }]
  })

  tags = {
    Project = "resilientops"
  }
}

# Lets the Lambda ask AWS for the cluster's connection details (endpoint, certificate)
resource "aws_iam_role_policy" "lambda_eks_describe" {
  name = "resilientops-lambda-eks-describe" # Name for this inline policy
  role = aws_iam_role.remediation_lambda.id # Attach it to the same Lambda role from Step 21

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"                  # Grant (not deny) permission
      Action   = "eks:DescribeCluster"    # The specific AWS API action needed
      Resource = aws_eks_cluster.main.arn # ONLY for our specific cluster, not every EKS cluster in the account
    }]
  })
}

# Basic permission every Lambda needs: write its own logs to CloudWatch Logs
resource "aws_iam_role_policy_attachment" "lambda_basic_logs" {
  role       = aws_iam_role.remediation_lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole" # AWS-managed policy: "let me write logs"
}

# Lets the Lambda run INSIDE our VPC (needed to reach the EKS cluster's private network endpoint)
resource "aws_iam_role_policy_attachment" "lambda_vpc_access" {
  role       = aws_iam_role.remediation_lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole" # AWS-managed policy: "let me attach network interfaces inside a VPC"
}

# ---------- The actual "bridge" — tells EKS to trust this IAM role ----------
resource "aws_eks_access_entry" "remediation_lambda" {
  cluster_name  = aws_eks_cluster.main.name           # Which cluster this trust applies to
  principal_arn = aws_iam_role.remediation_lambda.arn # WHO we're trusting — our Lambda's role
  type          = "STANDARD"                          # A normal (not admin, not node) access entry
}

# ---------- WHAT that trusted identity is allowed to do inside the cluster ----------
resource "aws_eks_access_policy_association" "remediation_lambda_edit" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = aws_iam_role.remediation_lambda.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy" # AWS-managed EKS policy: allows editing resources like pods, deployments — NOT full admin (e.g., can't change cluster-level settings)

  access_scope {
    type = "cluster" # Apply this permission across the whole cluster (fine for our single-namespace learning project)
  }
}
# ---------- Security Group for the Lambda's network interface inside our VPC ----------
resource "aws_security_group" "lambda_remediation" {
  name        = "resilientops-lambda-remediation-sg" # Friendly name
  description = "SG for the remediation Lambda VPC network interface"
  vpc_id      = data.terraform_remote_state.network.outputs.vpc_id # Lives in our existing VPC

  egress {
    description = "Allow all outbound" # Needs to reach the EKS API and AWS services (STS, EKS)
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Project = "resilientops"
  }
}

# ---------- Let the Lambda's SG actually reach the cluster's control plane ----------
resource "aws_security_group_rule" "allow_lambda_to_cluster" {
  type                     = "ingress" # This is an INBOUND rule, from the cluster's perspective
  from_port                = 443       # HTTPS — the Kubernetes API always speaks HTTPS
  to_port                  = 443
  protocol                 = "tcp"
  security_group_id        = aws_eks_cluster.main.vpc_config[0].cluster_security_group_id # Attach this rule to the CLUSTER's own security group
  source_security_group_id = aws_security_group.lambda_remediation.id                     # Only allow traffic FROM our Lambda's SG specifically
  description              = "Allow remediation Lambda to reach the EKS API"
}

# ---------- The Lambda function itself ----------
resource "aws_lambda_function" "remediation" {
  function_name = "resilientops-remediation"          # Name shown in the AWS console
  role          = aws_iam_role.remediation_lambda.arn # The IAM badge from Step 21
  handler       = "remediate.lambda_handler"          # filename.function_name — tells Lambda which function to actually call
  runtime       = "python3.12"                        # Must match the Python version we packaged dependencies for
  timeout       = 30                                  # Max seconds before AWS kills the execution — generous for a simple pod delete
  memory_size   = 256                                 # MB of RAM allocated — small, cheap, plenty for this task

  filename         = "../../lambda/remediation.zip"                   # The zip we just built
  source_code_hash = filebase64sha256("../../lambda/remediation.zip") # Lets Terraform detect when the code CHANGES, so it knows to redeploy

  vpc_config {
    subnet_ids         = data.terraform_remote_state.network.outputs.private_subnet_ids # Run inside our private subnets
    security_group_ids = [aws_security_group.lambda_remediation.id]                     # Attach the SG we just made
  }

  tags = {
    Project = "resilientops"
  }
}

# ---------- Let SNS actually be allowed to invoke this Lambda ----------
resource "aws_lambda_permission" "allow_sns" {
  statement_id  = "AllowSNSInvoke"        # Just an internal identifier for this permission
  action        = "lambda:InvokeFunction" # The specific action being allowed
  function_name = aws_lambda_function.remediation.function_name
  principal     = "sns.amazonaws.com"      # WHO is allowed to invoke it — the SNS service itself
  source_arn    = aws_sns_topic.alerts.arn # ONLY from our specific topic, not any SNS topic in AWS
}

# ---------- Subscribe the Lambda to our existing alerts topic (alongside your email) ----------
resource "aws_sns_topic_subscription" "lambda_remediation" {
  topic_arn = aws_sns_topic.alerts.arn            # Same topic from Phase 4 — no changes to the alarm itself needed
  protocol  = "lambda"                            # Deliver by invoking a Lambda, instead of email
  endpoint  = aws_lambda_function.remediation.arn # WHICH Lambda to invoke
}

# ---------- Tiny table to track when remediation last ran, to prevent loops ----------
resource "aws_dynamodb_table" "remediation_cooldown" {
  name         = "resilientops-remediation-cooldown" # Table name
  billing_mode = "PAY_PER_REQUEST"                   # No idle cost — pay only per read/write, and we'll do very few
  hash_key     = "lock_id"                           # The single key we'll look up by

  attribute {
    name = "lock_id" # Must declare the key's name and type
    type = "S"       # S = String
  }

  tags = {
    Project = "resilientops"
  }
}

# Let the Lambda read/write this specific table
resource "aws_iam_role_policy" "lambda_dynamodb_cooldown" {
  name = "resilientops-lambda-dynamodb-cooldown"
  role = aws_iam_role.remediation_lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["dynamodb:GetItem", "dynamodb:PutItem"]    # Only the two specific actions our code needs — least privilege
      Resource = aws_dynamodb_table.remediation_cooldown.arn # Only THIS table, not every DynamoDB table in the account
    }]
  })
}
