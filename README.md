# SLM DevOps Infrastructure (Terraform)

Pure Infrastructure-as-Code (**Terraform** with wrapped official AWS Registry modules) for provisioning the AWS cloud foundation of **SLM-DevOps-Assistant** in `eu-west-1`.

> Kubernetes deployments and Helm charts live in the sibling repository: **`SLM-DevOps-Helm`**.

## Provisioned AWS Resources

- **`modules/vpc`** *(wraps `terraform-aws-modules/vpc/aws`)*: Best-practice 2-AZ VPC (`10.0.0.0/16`) where **only the AWS ALB and 1 shared NAT Gateway** sit in `public_subnets`, while **all EKS worker nodes & pods run in `private_subnets`** with zero public IPs.
- **`modules/ecr`** *(wraps `terraform-aws-modules/ecr/aws`)*: 4 private ECR repositories (`slm-devops/chat-ui`, `orchestrator`, `sandbox-mcp`, `slm-inference`) with scan-on-push and 5-image retention.
- **`modules/eks`** *(wraps `terraform-aws-modules/eks/aws` + `terraform-aws-modules/iam/aws`)*: EKS `1.33`, OIDC/IRSA, EBS CSI driver, `2 x m7i-flex.large` (8 GiB RAM Free-Tier-eligible) CPU nodes with IMDSv2 `hop_limit = 1`, and an optional `enable_gpu_node_group` toggle (`false` by default).
- **`modules/addons`** *(wraps `aws-ia/eks-blueprints-addons/aws`)*: AWS Load Balancer Controller (IRSA + Helm), Metrics Server, **External Secrets Operator (ESO)** (least-privilege IRSA), and **Argo CD** (private `ClusterIP` GitOps controller).
- **`modules/secrets`**: Provisions empty AWS Secrets Manager containers (`slm-devops/orchestrator`, `slm-devops/slm-inference`) with zero secret values in Terraform state.
- **`modules/github_oidc`**: Provisions the GitHub Actions OIDC provider and a least-privilege IAM Role (`github_actions_ecr_role_arn`) scoped strictly to `main` branch pushes on the 4 ECR repositories.

## Automation (Layer 1 — Terraform CI/CD)

Infrastructure changes are managed via [`.github/workflows/terraform.yml`](.github/workflows/terraform.yml) using **S3 remote state** (native lockfile) and **keyless GitHub OIDC**:
- **Pull Requests**: Runs `terraform fmt -check`, `validate`, and posts `terraform plan` as a PR comment.
- **Merge to `main`**: Saves `tfplan`, pauses at the `production` GitHub Environment approval gate, then runs `terraform apply`.

## Scripts

- `scripts/bootstrap-state.sh` — Day-0 one-time setup: creates the encrypted S3 remote state bucket, GitHub OIDC provider, and Terraform OIDC IAM role.
- `scripts/teardown.sh` — Cleanly removes the Argo CD `Application` and Ingress/ALB first before running `terraform destroy`.
