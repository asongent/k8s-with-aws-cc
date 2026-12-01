data "aws_ami" "ubuntu_2404" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# Workstation
resource "aws_instance" "workstation" {
  ami                         = data.aws_ami.ubuntu_2404.id
  key_name                    = var.key_pair
  instance_type               = var.workstation_instance_type
  subnet_id                   = var.workstation_subnet_id
  vpc_security_group_ids      = [var.workstation_sg_id]
  associate_public_ip_address = true

  user_data = <<-EOF
              #!/bin/bash
              set -e

              # 1. Install kubectl via snap
              apt-get update -y
              apt install ansible-core -y
              snap install kubectl --classic

              # 2. Add kubecolor PPA/repository and install
              apt-get update -y
              apt-get install -y software-properties-common
              apt-get install kubecolor -y

              # 3. Add alias k=kubecolor to ubuntu and root user .bashrc
              for USER_HOME in /home/ubuntu /root; do
                if [ -d "$USER_HOME" ]; then
                  echo 'alias k=kubecolor' >> "$USER_HOME/.bashrc"
                  echo 'complete -o default -F __start_kubectl k' >> "$USER_HOME/.bashrc"
                  chown $(stat -c '%U:%G' "$USER_HOME") "$USER_HOME/.bashrc"
                fi
              done
              EOF

  user_data_replace_on_change = true
  tags = { Name = "workstation" }
  
  lifecycle {
    ignore_changes = [ami, user_data]
}
}

locals {
  master_userdata_gz_b64 = [
    for idx in range(var.control_plane_count) : base64gzip(templatefile("${path.module}/scripts/master-userdata.sh.tftpl", {
      node_index             = idx
      node_name              = format("master-%02d", idx + 1)
      env_name               = var.env_name
      s3_bucket_name         = var.s3_bucket_name
      control_plane_endpoint = var.control_plane_endpoint
      k8s_repo_version       = var.k8s_repo_version
      k8s_version            = var.k8s_version
      pod_subnet             = var.pod_subnet
      service_subnet         = var.service_subnet
      calico_version         = var.calico_version
    }))
  ]
}

resource "aws_instance" "control_plane" {
  count                       = var.control_plane_count
  ami                         = data.aws_ami.ubuntu_2404.id
  instance_type               = var.control_plane_instance_type
  #key_name                    = var.key_pair
  subnet_id                   = var.control_plane_subnet_id
  vpc_security_group_ids      = [var.control_plane_sg_id]
  associate_public_ip_address = false
  iam_instance_profile        = var.instance_profile_name
  

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
  user_data_base64 = base64encode(<<-EOF
    #!/bin/bash
    set -euo pipefail
    echo "${local.master_userdata_gz_b64[count.index]}" | base64 -d | gunzip | bash
  EOF
  )
  lifecycle {
    ignore_changes = [ami, user_data]
  }
  tags = {
    Name = format("%s-master-%d", var.env_name, count.index + 1)
    "kubernetes.io/cluster/kubernetes" = "owned"
  }
}


# 2. Worker Nodes Launch Template
resource "aws_launch_template" "workers" {
  name_prefix   = "${var.env_name}-k8s-worker-"
  image_id      = data.aws_ami.ubuntu_2404.id
  instance_type = var.data_plan_instance_type
  #key_name      = var.key_pair
  depends_on    = [aws_instance.control_plane]

  iam_instance_profile {
    name = var.instance_profile_name
  }

  vpc_security_group_ids = [var.data_plane_sg_id]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  user_data = base64encode(templatefile("${path.module}/scripts/worker-userdata.sh.tftpl", {
    env_name         = var.env_name
    s3_bucket_name   = var.s3_bucket_name
    k8s_repo_version = var.k8s_repo_version
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      "kubernetes.io/role/internal-elb"  = "1"
      "kubernetes.io/cluster/kubernetes" = "owned"
      Name                               = format("%s-worker", var.env_name)
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# 3. Worker Nodes Auto Scaling Group (scales automatically via var.data_plane_count)
resource "aws_autoscaling_group" "workers" {
  name                = "${var.env_name}-k8s-workers-asg"
  vpc_zone_identifier = [var.data_plane_subnet_id]
  min_size            = var.min_worker_count
  max_size            = var.max_worker_count
  desired_capacity    = var.desired_capacity
  depends_on = [aws_instance.control_plane, aws_launch_template.workers]
  launch_template {
    id      = aws_launch_template.workers.id
    version = "$Latest"
  }
  lifecycle {
    ignore_changes = [desired_capacity]
  }

  tag {
    key                 = "kubernetes.io/cluster/kubernetes"
    value               = "owned"
    propagate_at_launch = true
  }
  tag {
    key                 = "k8s.io/cluster-autoscaler/enabled"
    value               = "true"
    propagate_at_launch = false
  }

  tag {
    key                 = "k8s.io/cluster-autoscaler/kubernetes"
    value               = "owned"
    propagate_at_launch = false
  }
}
