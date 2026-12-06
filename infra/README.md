# vLLM on GKE

I took the vLLM setup from my T4 run and moved it onto Kubernetes. I wrote Terraform that builds a GKE cluster with a GPU that costs nothing while idle, and Kubernetes manifests that serve the model through vLLM. One `terraform apply` builds it, one `kubectl apply` serves the model, and one `terraform destroy` removes all of it.

**Status:** I've run the Kubernetes manifests on k3s on an NVIDIA T4, the same GPU as my Docker run, so the two compare directly. The Terraform passes `terraform validate`; I haven't run it on GKE with an L4 yet, so that column is still empty.

```
VPC (10.10.0.0/20, pods 10.20.0.0/16, services 10.30.0.0/20)
└── GKE cluster, zonal (us-central1-a), Workload Identity on
    ├── node pool "cpu"      e2-standard-2, 1 to 2 nodes, always on
    └── node pool "l4-spot"  g2-standard-8 + 1 NVIDIA L4, spot, 0 to 1 nodes, driver installed by GKE
        └── namespace llm
            ├── Deployment vllm  (probes on /health)
            └── Service vllm     (ClusterIP :8000, reached with port-forward)
```

## What I built and why

- **Its own VPC.** I gave the cluster its own network with secondary ranges for pods and services, so it never touches the project's default network and `terraform destroy` leaves nothing behind.
- **A zonal cluster.** One zone means one control plane, which GKE's free monthly credit covers.
- **Two node pools.** I kept a small CPU pool always on for system pods and tools, and put the GPU in its own pool that sits at 0 nodes. That way I never pay GPU prices to run a dashboard.
- **A spot L4 that scales from 0.** I put the GPU on spot pricing (roughly $0.30 to $0.40 an hour) because a lab can lose a node with 30 seconds' notice. I wouldn't do that for production serving. When the vLLM pod asks for an L4, the autoscaler adds the node; when it goes away, the node goes back to 0.
- **GKE installs the NVIDIA driver.** I set `gpu_driver_version = "LATEST"` on the pool instead of running the NVIDIA GPU Operator. It's one less thing to install and upgrade.
- **Probes sized for model loading.** vLLM takes minutes to download and load weights. I gave the startup probe up to 15 minutes so Kubernetes doesn't kill a pod that's still loading, and a readiness probe so no traffic arrives before the model is ready.
- **No public load balancer.** The Service is internal and I reach it with port-forward: nothing to pay for and nothing open to the internet.
- **Same model and settings as the T4 run** (Qwen2.5-1.5B, FP16, 4,096-token context), so the two sets of numbers compare directly. After that I'll move up to Qwen2.5-7B in BF16, which the L4 supports and the T4 doesn't.

## Files

| Path | What it does |
|---|---|
| `infra/terraform/network.tf` | The VPC and subnet |
| `infra/terraform/gke.tf` | The cluster, the CPU pool and the L4 spot pool (only when `gpu_enabled = true`) |
| `infra/terraform/variables.tf` | Project, zone, machine types, `gpu_enabled` |
| `k8s/base/` | vLLM Deployment and Service; runs on any Kubernetes cluster with a GPU |
| `k8s/gke/` | Adds the node selector that sends vLLM to the L4 spot pool |
| `scripts/k8s-bench.sh`, `scripts/k8s-sweep.sh` | The same load test and sweep as the T4 run, run inside the pod |

## Commands

```bash
cd infra/terraform && terraform init && terraform apply
$(terraform output -raw get_credentials)
kubectl apply -k k8s/gke                         # or k8s/base on a non-GKE cluster
kubectl -n llm port-forward svc/vllm 8000:8000
./scripts/k8s-bench.sh 1 20 && ./scripts/k8s-sweep.sh
terraform destroy
```

## Results

| | T4, Docker | T4, k3s | L4, GKE |
|---|---|---|---|
| Throughput at 1 user (tok/s) | 65 | 65 | |
| Throughput at 64 users (tok/s) | 1,013 | 1,020 | |
| Median TTFT at 1 user | 43 ms | 44 ms | |
| Users at once with first token under 500 ms | about 30 | about 20 | |
| KV capacity, 4,096-token requests | 85 | 82 (vLLM at 90% of GPU memory) | |
| `apply` to endpoint ready | n/a | 2 min 13 s with the image cached, plus 3 min 15 s to pull it | |
| Cost of one session | n/a | free (KodeKloud KodeBox) | |

Full sweep: `benchmarks/raw/kodebox-t4-sweep-20261205-2319.txt`.

- **What Kubernetes cost.** Same GPU, same model, so the gap between the first two columns is Kubernetes itself. At 1, 4 and 64 users there was none. From 8 to 32 users I got 4 to 11% less throughput and slower first tokens. I ran each level once, so I'll rerun before I call that real.
- **The first pod was evicted for disk pressure.** The vLLM image is 10 GB, and storing it pushed the node under its free-disk threshold. Kubernetes evicted the pod and tainted the node. A serving node needs two to three times the image size free while it pulls, which is why my L4 pool has a 100 GB disk.
- **Then it crash-looped, because of the Service name.** I named the Service `vllm`, so Kubernetes injected `VLLM_PORT=tcp://10.43.93.146:8000` into the pod, and vLLM reads every `VLLM_*` variable as its own setting. I turned the injected variables off with `enableServiceLinks: false`.
