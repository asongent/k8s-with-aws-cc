Here is the updated copy-able Markdown guide with the workstation/bastion `kubeconfig` setup added right before **3. Verify Nodes, CCM & StorageClasses**.


### HA Kubernetes Cluster, Cloud Controller Manager & Autoscaling Guide

> **Note:** `environments/prod-ha/terraform.tfstate` and `terraform.tfstate.backup` are stored locally in the repository tree. Move state to a remote backend (such as S3 with DynamoDB locking) if multiple operators apply changes, and avoid committing secrets or sensitive state files.

---

## Component & File Mapping

| Layer | Path(s) | Responsibility |
| :--- | :--- | :--- |
| **Environment Config** | `environments/prod-ha/{main,nlb,outputs,providers,terraform.tfvars,variables}.tf` | Wires modules for `prod-ha`, defines AWS Network Load Balancers (`nlb.tf`), and supplies environment variables (`terraform.tfvars`). |
| **Network & Storage** | `modules/vpc/`, `modules/subnets/`, `modules/security_groups/`, `modules/s3_bucket/` | Provisions VPC, subnets, security groups, and S3 bucket resources. |
| **IAM & Cloud Policies** | `modules/iam/`, `modules/aws-ccm-policy.json`, `modules/policies.json` | Creates IAM roles and policies (including bootstrap, AWS Cloud Controller Manager, and Cluster Autoscaler permissions). |
| **Compute & Bootstrap** | `modules/servers/main.tf`, `modules/servers/scripts/{master-userdata.sh.tftpl,worker-userdata.sh.tftpl}` | Provisions control-plane and worker instances/ASG (`prod-ha-k8s-workers-asg`) and runs node bootstrap scripts. |
| **Autoscaler & Tests** | `test-resources/cluster-autoscaler/values.yaml`, `test-resources/deploy.yaml`, `test-resources/sts.yaml` | Configures Helm values for Cluster Autoscaler and provides `Deployment` (`deploy.yaml`) and `StatefulSet` (`sts.yaml`) test manifests. |

---

## Core Platform Capabilities

* **AWS Cloud Controller Manager (CCM):** Bridges Kubernetes with AWS APIs using `modules/aws-ccm-policy.json` and `environments/prod-ha/nlb.tf` to reconcile node metadata/lifecycle and manage load balancers for `LoadBalancer` Services.
* **Dynamic Storage Provisioning (`StorageClass` & CSI):** Enables `PersistentVolumeClaim` / `StatefulSet` `volumeClaimTemplates` (`test-resources/sts.yaml`) to dynamically provision block storage (such as AWS EBS) on demand rather than requiring manual static `PersistentVolume` creation.
* **Cluster Autoscaler:** Scales `prod-ha-k8s-workers-asg` between `min_worker_count = 1` and `max_worker_count = 10` (`desired_capacity = 1`) based on `Pending` pod scheduling needs and node scale-down rules.

---

## Deployment Workflow

### 1. Initialize and Plan Terraform

Navigate to `environments/prod-ha`, verify `terraform.tfvars` (`min_worker_count = 1`, `max_worker_count = 10`, `desired_capacity = 1`), and run:

```bash
cd environments/prod-ha
terraform init
terraform plan
```

*Verification:* `terraform plan` exits cleanly with expected VPC, subnet, security group, S3, IAM (including CCM and autoscaler policies), NLB, and server/ASG resources.

### 2. Apply Infrastructure

Provision networking, IAM policies, NLB, and control-plane/worker nodes:

```bash
terraform apply
```

*Verification:* `terraform apply` completes cleanly, `prod-ha-k8s-workers-asg` is created with bounds `1` to `10`, and nodes bootstrap via `master-userdata.sh.tftpl` and `worker-userdata.sh.tftpl`.

### 3. Configure `kubeconfig` on Workstation / Bastion

SSH into your workstation or bastion host, download the generated `kubeconfig` file from the AWS S3 bucket (via AWS CLI or the AWS Management Console), and place it at `~/.kube/config`:

```bash
s3_bucket_name=prod-ha-202601122
env_name=prod-ha

ssh  -i ~/.ssh/<key_pair> ubuntu@<workstation_Public_Ip>
mkdir -p ~/.kube
aws s3 cp s3://$s3_bucket_name/$env_name/config.yaml  ~/.kube/config
chmod 600 ~/.kube/config
```

*Verification:* `~/.kube/config` exists with permissions `600`, and `kubectl cluster-info` connects to the cluster API endpoint without authentication errors.

### 4. Verify Nodes, CCM & StorageClasses

Confirm node readiness, Cloud Controller Manager status, and available `StorageClass` objects:

```bash
kubectl get nodes -o wide
kubectl get pods -n kube-system
kubectl get storageclass
```

*Verification:* Nodes report `Ready`, CCM/core system pods are running without cloud-provider errors, and a `StorageClass` is present for dynamic volume provisioning.

### 5. Deploy Cluster Autoscaler

Configure `test-resources/cluster-autoscaler/values.yaml` with `cloudProvider: aws`, `autoDiscovery.clusterName`, `autoscalingGroups` (`prod-ha-k8s-workers-asg`, `minSize: 1`, `maxSize: 10`), and `extraArgs` (`v: "4"`, `expander: least-waste`, `scale-down-utilization-threshold: "0.5"`, `scale-down-unneeded-time: 10m`, `scale-down-delay-after-add: 10m`, `skip-nodes-with-local-storage: "false"`, `skip-nodes-with-system-pods: "false"`), then deploy:

```bash
helm upgrade --install cluster-autoscaler test-resources/cluster-autoscaler \
  --namespace kube-system \
  -f test-resources/cluster-autoscaler/values.yaml
```

*Verification:* The Cluster Autoscaler pod in `kube-system` is `Running` and registers `prod-ha-k8s-workers-asg` with `min 1` and `max 10` and zero `AccessDenied` errors.

### 6. Run Autoscaling & Stateful Verification

Test scale-up and scale-down with `test-resources/deploy.yaml` (and stateful/PVC behavior with `test-resources/sts.yaml`), then clean up:

```bash
kubectl apply -f test-resources/deploy.yaml
kubectl get pods,nodes -w
kubectl scale deployment web --replicas=1
kubectl delete -f test-resources/deploy.yaml
```

*Verification:* Excess `Pending` pods trigger scale-up in `prod-ha-k8s-workers-asg`; after scaling down and deleting the test workload, excess worker nodes drain and return to `1` once scale-down timers complete.

