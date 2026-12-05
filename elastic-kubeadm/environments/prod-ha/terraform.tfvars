aws_region            = "us-west-2"
control_plane_sg_name = "control-plane"
data_plane_sg_name    = "data-plane"
workstation_sg_name   = "workstation-dev"
key_pair              = "newgen"
vpc_name              = "newgent-dev-network"
vpc_cidr              = "192.168.0.0/16"
control_plane_cidr    = "192.168.1.0/24"
data_plane_cidr       = "192.168.2.0/24"
workstation_cidr      = "192.168.3.0/24"
availability_zone     = "us-west-2a"


control_plane_subnet_name = "control-plane-dev"
data_plane_subnet_name    = "data_plane-dev"
workstation_subnet_name   = "workstion-dev"

workstation_instance_type   = "t3.xlarge"
control_plane_instance_type = "m6i.xlarge"
data_plan_instance_type     = "m6i.xlarge"

cluster_role_name                  = "service-dev-role"
cluster_policy_name                = "service-dev-policy"
cluster_instance_profile_name      = "service-role-dev"
work_station_role_name             = "workstation-dev-role"
work_station_instance_profile_name = "workstation-dev-profile"


control_plane_count = "2"

service_subnet   = "10.96.0.0/12"
pod_subnet       = "10.244.0.0/16"
calico_version   = "v3.33.1"
k8s_version      = "v1.36.4"
k8s_repo_version = "v1.36"
min_worker_count = 1
max_worker_count = 10
desired_capacity = 2
env_name         = "prod-ha"
s3_bucket_name   = "prod-ha-202601122"

volume_worker_size       = "300"
volume_worker_type       = "gp3"
volume_worker_iops       = "3000"
volume_worker_throughput = "125"

volume_control_plane_size       = "80"
volume_control_plane_type       = "gp3"
volume_control_plane_iops       = "3000"
volume_control_plane_throughput = "125"
