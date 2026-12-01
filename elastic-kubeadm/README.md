Here is the updated copy-able Markdown guide with the workstation/bastion `kubeconfig` setup added right before **3. Verify Nodes, CCM & StorageClasses**.

```markdown
# HA Kubernetes Cluster, Cloud Controller Manager & Autoscaling Guide

## Repository Structure

```text
├── README.nd
├── environments/
│   └── prod-ha/
│       ├── main.tf
│       ├── nlb.tf
│       ├── outputs.tf
│       ├── providers.tf
│       ├── terraform.tfstate
│       ├── terraform.tfstate.backup
│       ├── terraform.tfvars
│       └── variables.tf
├── img/
│   ├── all-nodes.png
│   ├── app-test.png
│   ├── s3-bucket-config.png
│   └── services-avail.png
├── modules/
│   ├── aws-ccm-policy.json
│   ├── iam/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── policies.json
│   ├── s3_bucket/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── security_groups/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── servers/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   ├── scripts/
│   │   │   ├── master-userdata.sh.tftpl
│   │   │   ├── master-userdata.sh.tftpl-old
│   │   │   ├── old-worker.sh
│   │   │   └── worker-userdata.sh.tftpl
│   │   └── variables.tf
│   ├── subnets/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   └── vpc/
│       ├── main.tf
│       ├── outputs.tf
│       └── variables.tf
└── test-resources/
    ├── cluster-autoscaler/
    │   ├── Chart.yaml
    │   ├── README.md
    │   ├── README.md.gotmpl
    │   ├── templates/
    │   └── values.yaml
    ├── deploy.yaml
    └── sts.yaml
```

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
aws s3 cp s3://$s3_bucket_name/$env_name/config  ~/.kube/config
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

```



<!-- ```markdown
# HA Kubernetes Cluster & Cluster Autoscaler Deployment Guide

## Repository Structure

```bash
├── README.nd
├── environments/
│   └── prod-ha/
│       ├── main.tf
│       ├── nlb.tf
│       ├── outputs.tf
│       ├── providers.tf
│       ├── terraform.tfvars
│       └── variables.tf
├── img/
│   ├── all-nodes.png
│   ├── app-test.png
│   ├── s3-bucket-config.png
│   └── services-avail.png
├── modules/
│   ├── aws-ccm-policy.json
│   ├── iam/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── policies.json
│   ├── s3_bucket/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── security_groups/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── servers/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   ├── scripts/
│   │   │   ├── master-userdata.sh.tftpl
│   │   │   ├── master-userdata.sh.tftpl-old
│   │   │   ├── old-worker.sh
│   │   │   └── worker-userdata.sh.tftpl
│   │   └── variables.tf
│   ├── subnets/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   └── vpc/
│       ├── main.tf
│       ├── outputs.tf
│       └── variables.tf
└── test-resources/
    ├── cluster-autoscaler/
    ├── deploy.yaml
    └── sts.yaml
```

> **Note:** `environments/prod-ha/terraform.tfstate` and `terraform.tfstate.backup` are stored locally in the repository tree. Move state to a remote backend (such as S3 with DynamoDB locking) if multiple operators apply changes, and avoid committing secrets or sensitive state files.

---

## Component & File Mapping

| Layer | Path(s) | Responsibility |
| :--- | :--- | :--- |
| **Environment Config** | `environments/prod-ha/{main,nlb,outputs,providers,terraform.tfvars,variables}.tf` | Wires modules for `prod-ha`, defines AWS Network Load Balancers (`nlb.tf`), and supplies environment variables (`terraform.tfvars`). |
| **Network & Storage** | `modules/vpc/`, `modules/subnets/`, `modules/security_groups/`, `modules/s3_bucket/` | Provisions VPC, subnets, security groups, and S3 bucket resources. |
| **IAM & Cloud Policies** | `modules/iam/`, `modules/aws-ccm-policy.json`, `modules/policies.json` | Creates IAM roles and policies (including bootstrap permissions and Cluster Autoscaler permissions on the worker/service role). |
| **Compute & Bootstrap** | `modules/servers/main.tf`, `modules/servers/scripts/{master-userdata.sh.tftpl,worker-userdata.sh.tftpl}` | Provisions control-plane and worker instances/ASG (`prod-ha-k8s-workers-asg`) and runs node bootstrap scripts. |
| **Autoscaler & Tests** | `test-resources/cluster-autoscaler/values.yaml`, `test-resources/deploy.yaml`, `test-resources/sts.yaml` | Configures Helm values for Cluster Autoscaler and provides `Deployment` (`deploy.yaml`) and `StatefulSet` (`sts.yaml`) test manifests. |

---

## Deployment Workflow

### 1. Initialize and Plan Terraform

Navigate to `environments/prod-ha`, verify `terraform.tfvars` (including worker scaling bounds `min_worker_count = 1`, `max_worker_count = 10`, and `desired_capacity = 1`), and run:

```bash
cd environments/prod-ha
terraform init
terraform plan
```

*Verification:* `terraform plan` exits cleanly with expected VPC, subnet, security group, S3, IAM, NLB, and server/ASG resources and zero syntax or provider errors.

### 2. Apply Infrastructure

Provision VPC, subnets, security groups, IAM policies, NLB, and nodes:

```bash
terraform apply
```

*Verification:* `terraform apply` completes with status `0`, IAM policies are attached to the service/instance role, `prod-ha-k8s-workers-asg` is created with `min_size = 1` and `max_size = 10`, and control-plane and worker nodes bootstrap cleanly via `master-userdata.sh.tftpl` and `worker-userdata.sh.tftpl`.

### 3. Verify Kubernetes Nodes

Check cluster node readiness before deploying add-ons:

```bash
kubectl get nodes -o wide
```

*Verification:* Control-plane nodes and the initial worker node (`desired_capacity = 1`) report `Ready`.

### 4. Deploy Cluster Autoscaler

Update `test-resources/cluster-autoscaler/values.yaml` with `cloudProvider: aws`, `autoDiscovery.clusterName` (matching your `k8s.io/cluster-autoscaler/<cluster-name>` ASG tag), `autoscalingGroups` (`prod-ha-k8s-workers-asg`, `minSize: 1`, `maxSize: 10`), and `extraArgs` (`v: "4"`, `stderrthreshold: info`, `logtostderr: "true"`, `expander: least-waste`, `scale-down-utilization-threshold: "0.5"`, `scale-down-unneeded-time: 10m`, `scale-down-delay-after-add: 10m`, `skip-nodes-with-local-storage: "false"`, `skip-nodes-with-system-pods: "false"`). Then install or upgrade in `kube-system`:

```bash
helm upgrade --install cluster-autoscaler test-resources/cluster-autoscaler \
  --namespace kube-system \
  -f test-resources/cluster-autoscaler/values.yaml
```

*Verification:* `kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-cluster-autoscaler` shows `Running`, and `kubectl logs -n kube-system -l app.kubernetes.io/name=aws-cluster-autoscaler --tail=100` shows `prod-ha-k8s-workers-asg` registered with `min 1` and `max 10` and no `AccessDenied` errors.

### 5. Run Autoscaling Verification

Validate scale-up and scale-down using `test-resources/deploy.yaml` (or `test-resources/sts.yaml` for stateful testing) with sufficient replicas and resource `requests` to trigger `Pending` pods, then scale replicas back down and delete the test manifest:

```bash
kubectl apply -f test-resources/deploy.yaml
kubectl get pods,nodes -w
kubectl scale deployment web --replicas=1
kubectl delete -f test-resources/deploy.yaml
```

*Verification:* Excess `Pending` pods trigger scale-up in `prod-ha-k8s-workers-asg`; after scaling down and deleting the test workload, excess worker nodes drain and scale back down to `1` once scale-down timers complete.

```

 -->
