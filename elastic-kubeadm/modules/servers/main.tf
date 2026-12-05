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
  iam_instance_profile        = var.work_station_instance_profile_name

  user_data = templatefile("${path.module}/scripts/workstation-userdata.sh.tftpl", {
    s3_bucket_name = var.s3_bucket_name
    env_name       = var.env_name
  })
  
  root_block_device {
    volume_size           = "80"    
    volume_type           = "gp3"     
    iops                  = "3000"
    throughput            = "125"
    delete_on_termination = true
    encrypted             = true
  }
  user_data_replace_on_change = true

  tags = {
    Name = "workstation"
  }
  lifecycle {
    ignore_changes = [ami]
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
  iam_instance_profile        = var.cluster_instance_profile_name

  root_block_device {
    volume_size           = var.volume_control_plane_size       # e.g., 200
    volume_type           = var.volume_control_plane_type       # e.g., "gp3"
    iops                  = var.volume_control_plane_iops
    throughput            = var.volume_control_plane_throughput
    delete_on_termination = true
    encrypted             = true
  }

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
    name = var.cluster_instance_profile_name
  }

  vpc_security_group_ids = [var.data_plane_sg_id]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
  block_device_mappings {
    device_name = "/dev/sda1"
    ebs {
      volume_size           = var.volume_worker_size
      volume_type           = var.volume_worker_type
      iops                  = var.volume_worker_iops
      throughput            = var.volume_worker_throughput
      delete_on_termination = true
      encrypted             = true
    }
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
