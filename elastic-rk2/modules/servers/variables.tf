


variable "workstation_instance_type" {}
variable "control_plane_instance_type" {}
variable "data_plan_instance_type" {}

variable "env_name" {}
variable "control_plane_count" {}
# variable "desired_worker_count" {}
variable "min_worker_count" {}
variable "max_worker_count" {}
variable "desired_capacity" {}

variable "control_plane_endpoint" {}
variable "key_pair" {}

variable "workstation_subnet_id" {}

variable "control_plane_subnet_id" {}
variable "data_plane_subnet_id" {}
variable "workstation_sg_id" {}

variable "control_plane_sg_id" {}
variable "data_plane_sg_id" {}

#variable "k8s_repo_version" {}


variable "k8s_version" {}


variable "pod_subnet" {}
variable "service_subnet" {}
variable "calico_version" {}

variable "s3_bucket_name" {}

variable "cluster_instance_profile_name" {}
variable "work_station_instance_profile_name" {}
variable "work_station_role_name" {}
variable "cluster_role_name" {}
variable "cluster_policy_name" {}

variable "volume_worker_size" {}
variable "volume_worker_type" {}
variable "volume_worker_iops" {}
variable "volume_worker_throughput" {}

variable "volume_control_plane_size" {}
variable "volume_control_plane_type" {}
variable "volume_control_plane_iops" {}
variable "volume_control_plane_throughput" {}