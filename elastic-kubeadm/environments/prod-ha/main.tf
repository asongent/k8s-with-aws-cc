module "s3_bucket" {
  source         = "../../modules/s3_bucket"
  env_name       = var.env_name
  s3_bucket_name = var.s3_bucket_name
}

module "vpc" {
  source   = "../../modules/vpc"
  vpc_name = var.vpc_name
  vpc_cidr = var.vpc_cidr

}

module "subnets" {
  source                    = "../../modules/subnets"
  vpc_id                    = module.vpc.vpc_id
  availability_zone         = var.availability_zone
  internet_gateway_id       = module.vpc.igw_id
  control_plane_cidr        = var.control_plane_cidr
  data_plane_cidr           = var.data_plane_cidr
  workstation_cidr          = var.workstation_cidr
  control_plane_subnet_name = var.control_plane_subnet_name
  data_plane_subnet_name    = var.data_plane_subnet_name
  workstation_subnet_name   = var.workstation_subnet_name
  depends_on                = [module.vpc]
}

module "security_groups" {
  source                = "../../modules/security_groups"
  vpc_id                = module.vpc.vpc_id
  control_plane_sg_name = var.control_plane_sg_name
  data_plane_sg_name    = var.data_plane_sg_name
  workstation_sg_name   = var.workstation_sg_name
  depends_on            = [module.vpc]
}

module "iam" {
  source                             = "../../modules/iam"
  cluster_role_name                  = var.cluster_role_name
  cluster_policy_name                = var.cluster_policy_name
  cluster_instance_profile_name      = var.cluster_instance_profile_name
  work_station_role_name             = var.work_station_role_name
  work_station_instance_profile_name = var.work_station_instance_profile_name
  s3_bucket_name                     = var.s3_bucket_name
  env_name                           = var.env_name
}

module "servers" {
  source                             = "../../modules/servers"
  env_name                           = var.env_name
  s3_bucket_name                     = module.s3_bucket.k8s_bootstrap_bucket_id # Must match actual bucket name with account ID
  workstation_instance_type          = var.workstation_instance_type
  control_plane_instance_type        = var.control_plane_instance_type
  data_plan_instance_type            = var.data_plan_instance_type
  control_plane_count                = var.control_plane_count
  min_worker_count                   = var.min_worker_count
  max_worker_count                   = var.max_worker_count
  desired_capacity                   = var.desired_capacity
  control_plane_endpoint             = var.control_plane_count > 1 ? "${aws_lb.k8s_api[0].dns_name}:6443" : ""
  key_pair                           = var.key_pair
  service_subnet                     = var.service_subnet
  pod_subnet                         = var.pod_subnet
  calico_version                     = var.calico_version
  k8s_version                        = var.k8s_version
  k8s_repo_version                   = var.k8s_repo_version
  workstation_subnet_id              = module.subnets.workstation_subnet_id
  control_plane_subnet_id            = module.subnets.control_plane_subnet_id
  data_plane_subnet_id               = module.subnets.data_plane_subnet_id
  workstation_sg_id                  = module.security_groups.workstation_sg_id
  control_plane_sg_id                = module.security_groups.control_plane_sg_id
  data_plane_sg_id                   = module.security_groups.data_plane_sg_id
  cluster_instance_profile_name      = var.cluster_instance_profile_name
  cluster_role_name                  = var.cluster_role_name
  cluster_policy_name                = var.cluster_policy_name
  work_station_role_name             = var.work_station_role_name
  work_station_instance_profile_name = var.work_station_instance_profile_name
  depends_on                         = [module.iam, module.subnets, module.security_groups, module.s3_bucket]
  volume_worker_size                 = var.volume_worker_size
  volume_worker_type                 = var.volume_worker_type
  volume_worker_iops                 = var.volume_worker_iops
  volume_worker_throughput           = var.volume_worker_throughput
  volume_control_plane_size          = var.volume_control_plane_size
  volume_control_plane_type          = var.volume_control_plane_type
  volume_control_plane_iops          = var.volume_control_plane_iops
  volume_control_plane_throughput    = var.volume_control_plane_throughput
}
