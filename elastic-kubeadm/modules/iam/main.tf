data "aws_iam_policy" "ebs_csi_driver" {
  name = "AmazonEBSCSIDriverPolicy"
}

## Policies
resource "aws_iam_policy" "cluster_services_policy" {
  name        = var.cluster_policy_name
  description = "Permissions for EBS, ELB, Target Groups, and S3 access"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ec2:CreateVolume", "ec2:DeleteVolume"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["elasticloadbalancing:*"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:*"]
        Resource = "*"
      }
    ]
  })
}

## Roles for server profiles
resource "aws_iam_role" "cluster_services_role" {
  name = var.cluster_role_name
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

## Policies Attachments
resource "aws_iam_role_policy_attachment" "ebs_csi_driver" {
  role       = aws_iam_role.cluster_services_role.name
  policy_arn = data.aws_iam_policy.ebs_csi_driver.arn
}

resource "aws_iam_role_policy_attachment" "attach_custom" {
  role       = aws_iam_role.cluster_services_role.name
  policy_arn = aws_iam_policy.cluster_services_policy.arn
}

## Instance Profile for control plane and worker nodes
resource "aws_iam_instance_profile" "cluster_instance_profile" {
  name = var.cluster_instance_profile_name
  role = aws_iam_role.cluster_services_role.name
}



resource "aws_iam_role_policy" "aws_ccm_policy" {
  name = "AWSCloudControllerManagerPolicy"
  role = aws_iam_role.cluster_services_role.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          # EC2 Instance & Topology Discovery
          "ec2:DescribeInstances",
          "ec2:DescribeRegions",
          "ec2:DescribeAvailabilityZones",
          "ec2:DescribeRouteTables",
          "ec2:DescribeSubnets",
          "ec2:DescribeVolumes",
          "ec2:CreateTags",
          "ec2:AttachVolume",
          "ec2:DetachVolume",
          
          # Describe toploy constrain

          "ec2:DescribeInstanceTopology",
          
          # Security Group Management (Fixes AuthorizeSecurityGroupIngress error)
          "ec2:DescribeSecurityGroups",
          "ec2:CreateSecurityGroup",
          "ec2:DeleteSecurityGroup",
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:AuthorizeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupEgress",

          # Elastic Load Balancing
          "elasticloadbalancing:DescribeLoadBalancers",
          "elasticloadbalancing:DescribeLoadBalancerAttributes",
          "elasticloadbalancing:CreateLoadBalancer",
          "elasticloadbalancing:DeleteLoadBalancer",
          "elasticloadbalancing:RegisterInstancesWithLoadBalancer",
          "elasticloadbalancing:DeregisterInstancesFromLoadBalancer",
          "elasticloadbalancing:ConfigureHealthCheck",
          "elasticloadbalancing:CreateLoadBalancerListeners",
          "elasticloadbalancing:DeleteLoadBalancerListeners",
          "elasticloadbalancing:ModifyLoadBalancerAttributes"
        ]
        Resource = "*"
      }
    ]
  })
}


# S3 Bucket Permissions for Kubernetes Join Artifacts

resource "aws_iam_role_policy" "k8s_bootstrap" {
  name = "${var.env_name}-k8s-bootstrap-policy"
  role = aws_iam_role.cluster_services_role.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.s3_bucket_name}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.s3_bucket_name}"
      },
      {
        Effect = "Allow"
        Action = [
          "ssm:PutParameter",
          "ssm:GetParameter",
          "ssm:DeleteParameter"
        ]
        Resource = "arn:aws:ssm:*:*:parameter/k8s/*"
      }
    ]
  })
}


## SSM to access worker nodes without SSH
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.cluster_services_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

## Cluster Auto Scaler
resource "aws_iam_role_policy" "cluster_autoscaler" {
  name = "${var.env_name}-cluster-autoscaler-policy"
  role = aws_iam_role.cluster_services_role.name 

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeTags",
          "ec2:DescribeImages",
          "ec2:DescribeInstanceTypes",
          "ec2:DescribeLaunchTemplateVersions",
          "ec2:GetInstanceTypesForInstanceRequirements"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "autoscaling:SetDesiredCapacity",
          "autoscaling:TerminateInstanceInAutoScalingGroup"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "autoscaling:ResourceTag/k8s.io/cluster-autoscaler/enabled" = "true"
          }
        }
      }
    ]
  })
}



# Role for bastion host to access S3 bucket for k8s join artifacts
resource "aws_iam_role" "workstation_role" {
  name = var.work_station_role_name
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "workstation_s3_access" {
  name = "${var.env_name}-workstation-s3-access-policy"
  role = aws_iam_role.workstation_role.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          # "s3:PutObject",
          "s3:GetObject",
          # "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.s3_bucket_name}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.s3_bucket_name}"
      },
      {
        Effect = "Allow"
        Action = [
          # "ssm:PutParameter",
          "ssm:GetParameter",
          # "ssm:DeleteParameter"
        ]
        Resource = "arn:aws:ssm:*:*:parameter/k8s/*"
      }
    ]
  })
}


# Instance Profile for Workstation
resource "aws_iam_instance_profile" "workstation_instance_profile" {
  name = var.work_station_instance_profile_name
  role = aws_iam_role.workstation_role.name
}
