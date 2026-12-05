variable "aws_region" {
  default = ""
}

variable "vpc_name" {}
variable "vpc_cidr" {}

variable "control_plane_cidr" {}
variable "data_plane_cidr" {}
variable "workstation_cidr" {}

variable "control_plane_subnet_name" {}
variable "data_plane_subnet_name" {}
variable "workstation_subnet_name" {}


variable "key_pair" {}
variable "control_plane_sg_name" {}
variable "data_plane_sg_name" {}
variable "workstation_sg_name" {}
variable "workstation_instance_type" {}
variable "control_plane_instance_type" {}
variable "data_plan_instance_type" {}
# variable "openvpn_sg_name" {}

# variable "internet_gateway_id" {
#   type        = string
#   description = "The ID of the Internet Gateway from the VPC module"
# }


variable "cluster_instance_profile_name" {}
variable "work_station_instance_profile_name" {}
variable "work_station_role_name" {}
variable "cluster_role_name" {}
variable "cluster_policy_name" {}

variable "control_plane_count" {
  description = "Number of Kubernetes control plane nodes (use 1 for dev, 3 for HA)"
  type        = number
}

variable "data_plane_count" {
  description = "Number of Kubernetes data plane nodes"
  type        = number
  default     = 1
}

variable "availability_zone" {}
variable "k8s_repo_version" {}
variable "k8s_version" {}
variable "pod_subnet" {}
variable "service_subnet" {}
variable "calico_version" {}
variable "min_worker_count" {}
variable "max_worker_count" {}
variable "env_name" {}
variable "s3_bucket_name" {}
variable "desired_capacity" {}


variable "volume_worker_size" {}
variable "volume_worker_type" {}
variable "volume_worker_iops" {}
variable "volume_worker_throughput" {}

variable "volume_control_plane_size" {}
variable "volume_control_plane_type" {}
variable "volume_control_plane_iops" {}
variable "volume_control_plane_throughput" {}