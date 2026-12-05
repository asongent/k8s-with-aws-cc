### Self-hosted Kubernetes Cluster on AWS with Cloud Controller Manager (CCM) Integration

This project provides two approaches for setting up a self-hosted Kubernetes cluster on AWS integrated with the AWS Cloud Controller Manager (CCM): one bootstrapped with [**kubeadm**](https://kubernetes.io/docs/reference/setup-tools/kubeadm/) and another using the [**Rancher Kubernetes Engine (RKE2)**](https://docs.rke2.io/) distribution.

#### Use Cases
* **Regulated, Air-Gapped, or Sovereignty-Bound Deployments:** Workloads in AWS GovCloud, isolated VPCs, or strict compliance environments requiring full ownership of `etcd` encryption, certificate rotation, OS hardening, and audit pipelines without relying on a black-box managed control plane.
* **Multi-Tenant SaaS & Ephemeral Preview Environments:** Spinning up dozens of isolated clusters per customer, PR, or dev team where EKS's hourly per-cluster fee becomes cost-prohibitive, while still needing automated AWS NLB provisioning per cluster.
* **Hybrid & Multi-Cloud Platforms:** Organizations running uniform self-managed clusters across on-premises data centers and AWS that want a single operational model (`kubeadm` + Terraform/Ansible) while using AWS CCM to integrate cloud networking and load balancers on AWS.
* **Custom CNI & High-Density Networking Workloads:** Platforms needing custom eBPF networking (e.g., Cilium without VPC CNI), specialized kernel tuning, or custom `kube-apiserver`/`etcd` configurations that EKS's managed control plane restricts, alongside native AWS load balancer and node lifecycle management.
* **Bleeding-Edge Kubernetes Testing & Platform Engineering:** Teams validating brand-new upstream Kubernetes releases (e.g., `v1.36`) before AWS EKS officially supports them, while testing real AWS NLB, EBS CSI, and Cluster Autoscaler integrations.

#### Deployment Approaches

- **1. Bootstrapping Directly with Terraform**
  Here, cluster configuration is baked directly into `IaC` rather than handed off to a separate configuration management step afterward. Terraform provisions the AWS infrastructure (VPC, subnets, route tables, security groups, S3 bucket, IAM roles and policies, NLB, and EC2 instances / Auto Scaling Groups) and renders `user_data` templates at apply time to bootstrap the cluster, with AWS Cloud Controller Manager integration and EBS CSI driver for dynamic provision. See: 
- - [Deployment](elastic-kubeadm/installation-steps.md)
  

- **2. Infrastructure Provisioning with Terraform and Cluster bootstrap with Ansible**
  Here, the underlying AWS infrastructure (VMs, VPC, subnets, route tables, security groups, and load balancers) is provisioned with Terraform, and then the Kubernetes cluster is bootstrapped and configured using Ansible.  See:
- - Instructions for [infrastructure provisioning](terraform-ansible/terraform-infra/infra-deployment.md)
- - Instructions for [cluster boostrap](terraform-ansible/ansible/cluster-deployment.md)


