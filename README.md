# SLM DevOps Assistant — AWS EKS & Terraform Infrastructure

Modular Infrastructure-as-Code (**Terraform** with official wrapped AWS modules) and **Kubernetes** deployment manifests for the `SLM-DevOps-Assistant` platform.

## Architecture Overview

- **Public Entry (`AWS ALB Ingress`)**: Routes `/` → `chat-ui` (`:3000`) and `/api/v1/auth/github/*` → `langgraph-orchestrator` (`:8000`) with `180s` idle timeout for sandbox analysis runs.
- **Core Platform (Private ClusterIP Services on EKS)**:
  - `chat-ui` (`:3000`) — Next.js 16 frontend
  - `langgraph-orchestrator` (`:8000`) — FastAPI + LangGraph multi-agent gateway
  - `redis` (`:6379`) — Stateful persistence for LangGraph thread checkpoints & encrypted OAuth tokens
  - `github-mcp-server` (`:8082`) — Official read-only/branch-PR GitHub MCP container
  - `sandbox-mcp-server` (`:8083`) — Non-root isolated multi-language Semgrep/Lizard/Ruff/test runner (`NetworkPolicy` + IMDSv2 isolated)
  - `slm-inference` (`:8080`) — Internal OpenAI-compatible SLM service endpoint (`http://slm-inference:8080/v1`), swappable from the inference proxy to quantized CPU/GPU Qwen or Phi models without changing orchestrator code.

## Verified AWS Account Compatibility (`eu-west-1`)

- **Amazon EKS (`1.33`)**: Unlocked (`100` clusters quota; Standard Support).
- **Compute (`EC2`)**: `16` On-Demand / `32` Spot standard CPU vCPUs (`2 x t3.large` default).
- **Networking (`VPC` / `ALB`)**: Zero-NAT-Gateway public-subnet topology to minimize Free Plan credit burn; IMDSv2 `hop_limit = 1` enforced on all worker nodes.
- **GPU Quotas (`G and VT`)**: `0` vCPUs by default; `enable_gpu_node_group` is `false` by default and can be toggled `true` once GPU quota is approved.

## Repository Structure

```text
SLM-DevOps-Infrastructure/
├── terraform/
│   ├── modules/
│   │   ├── vpc/        # Wraps terraform-aws-modules/vpc/aws
│   │   ├── ecr/        # Wraps terraform-aws-modules/ecr/aws
│   │   ├── eks/        # Wraps terraform-aws-modules/eks/aws
│   │   └── addons/     # Wraps aws-ia/eks-blueprints-addons/aws (ALB Controller)
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── providers.tf
│   ├── versions.tf
│   └── terraform.tfvars.example
├── k8s/                # Namespace, ConfigMap, Secrets template, Workloads, NetworkPolicies, Ingress
└── scripts/            # ECR build/push, K8s deploy, and clean ALB-first teardown
```

