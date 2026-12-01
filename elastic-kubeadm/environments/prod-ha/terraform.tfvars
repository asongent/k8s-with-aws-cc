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

workstation_instance_type   = "t3.medium"
control_plane_instance_type = "t3.medium"
data_plan_instance_type     = "t3.xlarge"

role_name             = "service-dev-role"
policy_name           = "service-dev-policy"
instance_profile_name = "service-role-dev"
control_plane_count   = "2"

service_subnet   = "10.96.0.0/12"
pod_subnet       = "10.244.0.0/16"
calico_version   = "v3.33.1"
k8s_version      = "v1.36.4"
k8s_repo_version = "v1.36"
min_worker_count = 1
max_worker_count = 10
desired_capacity = 1
env_name         = "prod-ha"
s3_bucket_name   = "prod-ha-202601122"

