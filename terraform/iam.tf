# Dedicated S3 staging bucket for Ansible community.aws.aws_ssm file transfers (no SSH port 22 needed)
resource "aws_s3_bucket" "ansible_ssm" {
  bucket        = "devops-bootcamp-ansible-ssm-${var.student_name}"
  force_destroy = true

  tags = {
    Name = "devops-bootcamp-ansible-ssm-${var.student_name}"
  }
}

resource "aws_s3_bucket_public_access_block" "ansible_ssm" {
  bucket                  = aws_s3_bucket.ansible_ssm.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "ansible_ssm" {
  bucket = aws_s3_bucket.ansible_ssm.id

  rule {
    id     = "expire-temp-ssm-transfers"
    status = "Enabled"
    filter {}
    expiration {
      days = 1
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# =============================================================================
# 1. Web Server IAM Role (Least Privilege: SSM + ECR Pull for this repo + S3 SSM staging)
# =============================================================================
resource "aws_iam_role" "web" {
  name               = "devops-web-role-${var.student_name}"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy_attachment" "web_ssm" {
  role       = aws_iam_role.web.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "web_least_privilege" {
  name = "devops-web-ecr-pull-and-ssm-staging"
  role = aws_iam_role.web.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ECRAuthToken"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "ECRPullAppRepoOnly"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage"
        ]
        Resource = aws_ecr_repository.app.arn
      },
      {
        Sid    = "AnsibleSSMStagingRead"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = "${aws_s3_bucket.ansible_ssm.arn}/*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "web" {
  name = "devops-web-profile-${var.student_name}"
  role = aws_iam_role.web.name
}

# =============================================================================
# 2. Ansible Controller IAM Role (Least Privilege: SSM Session to targets + S3 SSM staging)
# =============================================================================
resource "aws_iam_role" "controller" {
  name               = "devops-controller-role-${var.student_name}"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy_attachment" "controller_ssm" {
  role       = aws_iam_role.controller.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "controller_least_privilege" {
  name = "devops-controller-ssm-ansible"
  role = aws_iam_role.controller.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "SSMStartSessionToTargets"
        Effect = "Allow"
        Action = [
          "ssm:StartSession"
        ]
        Resource = [
          aws_instance.web.arn,
          aws_instance.monitoring.arn,
          "arn:aws:ssm:${var.aws_region}::document/AWS-StartInteractiveCommand",
          "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:document/SSM-SessionManagerRunShell"
        ]
      },
      {
        Sid    = "SSMManageOwnSessions"
        Effect = "Allow"
        Action = [
          "ssm:TerminateSession",
          "ssm:ResumeSession",
          "ssm:DescribeSessions",
          "ssm:DescribeInstanceInformation"
        ]
        Resource = "*"
      },
      {
        Sid    = "AnsibleSSMStagingBucket"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = aws_s3_bucket.ansible_ssm.arn
      },
      {
        Sid    = "AnsibleSSMStagingObjects"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = "${aws_s3_bucket.ansible_ssm.arn}/*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "controller" {
  name = "devops-controller-profile-${var.student_name}"
  role = aws_iam_role.controller.name
}

# =============================================================================
# 3. Monitoring Server IAM Role (Least Privilege: SSM + S3 SSM staging only, NO ECR)
# =============================================================================
resource "aws_iam_role" "monitoring" {
  name               = "devops-monitoring-role-${var.student_name}"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy_attachment" "monitoring_ssm" {
  role       = aws_iam_role.monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "monitoring_least_privilege" {
  name = "devops-monitoring-ssm-staging"
  role = aws_iam_role.monitoring.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AnsibleSSMStagingRead"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = "${aws_s3_bucket.ansible_ssm.arn}/*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "monitoring" {
  name = "devops-monitoring-profile-${var.student_name}"
  role = aws_iam_role.monitoring.name
}
