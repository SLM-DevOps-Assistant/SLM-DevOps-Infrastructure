# Deploy Bimo Code on AWS

[Architecture and local setup](../README.md) · [First deployment](#first-deployment) · [Operations](#operations) · [Teardown](#teardown)

Run these commands from the infrastructure repository root unless a step specifies another directory. The examples assume the [Helm repository](https://github.com/SLM-DevOps-Assistant/SLM-DevOps-Helm) is checked out at `../SLM-DevOps-Helm`. Use Terraform 1.10 or later (CI uses 1.11.4), AWS CLI, kubectl, Helm, Git, and Bash. The bootstrap script prints optional GitHub CLI commands.

## First deployment

### 1. Review the account and configuration

```bash
export AWS_REGION=eu-west-1
aws sts get-caller-identity
terraform version
terraform -chdir=terraform fmt -check -recursive
helm lint ../SLM-DevOps-Helm/charts/slm-devops
```

Review [variables.tf](../terraform/variables.tf) and [terraform.tfvars.example](../terraform/terraform.tfvars.example) before provisioning.

- **Account access.** Replace the account-specific `cluster_admin_principal_arns` default with approved IAM principals, or use `[]` if the cluster creator alone should administer EKS. The Terraform execution identity receives cluster creator access. Ensure the operator running kubectl has access too.
- **Region and capacity.** Update the two availability zones when changing regions. Confirm the configured Kubernetes version and instance types are available in the target account. Budget for the EKS control plane, EC2, NAT, ALB, EBS, storage, and data transfer while the environment exists.
- **State isolation.** The default `environment=dev` is a resource tag. The GitHub environment is called `production`. Neither changes the fixed S3 key `slm-devops/terraform.tfstate`. Give independent environments separate state locations and distinct resource names.
- **CI inputs.** Local `*.tfvars` files are ignored by Git. The workflow passes only `aws_region` and `create_github_oidc_provider=false` explicitly. Make any other overrides available to the CI plan through reviewed Terraform configuration or workflow inputs. Never place application credentials in those inputs.

### 2. Bootstrap state and identity

> [!WARNING]
> [bootstrap-state.sh](../scripts/bootstrap-state.sh) creates or updates a Terraform role with `AdministratorAccess` and repository-wide OIDC trust. The plan job uses this role, including for eligible pull requests, before the apply environment gate. Review trust and permissions before enabling AWS-backed CI. For shared environments, separate read-only planning from privileged apply and restrict who can run privileged workflows.

For a new environment, run the reviewed bootstrap script once with an authorized AWS identity. Set `GITHUB_ORG` and `GITHUB_REPO` first if using a fork. For an existing environment, confirm the bucket and role with its operator before making changes.

```bash
bash scripts/bootstrap-state.sh
```

The script blocks public bucket access, enables versioning and AES256 encryption, ensures the GitHub OIDC provider exists, and prints the values for these **infrastructure repository variables**.

| Variable | Source |
|---|---|
| `AWS_REGION` | Region selected for the state bucket and infrastructure |
| `TF_STATE_BUCKET` | Bootstrap bucket, default `slm-devops-tfstate-<account-id>-<region>` |
| `TF_AWS_ROLE_ARN` | Bootstrap Terraform role ARN |

Create the GitHub environment `production` and configure **required reviewers** if apply must wait for human approval. The environment name by itself does not enforce a review.

### 3. Provision the foundation

The [workflow](../.github/workflows/terraform.yml) runs for changes to `terraform/**` or the workflow file on pull requests and pushes targeting `main`. For an initial deployment without a code change, run **Terraform Infrastructure** manually from **main**.

1. Formatting, backend-disabled initialization, and validation run first. Initialization needs access to the provider and module registries.
2. With all three variables configured, the plan job authenticates through OIDC and initializes S3 locking. Pull requests receive the plan as a comment. Review any replacements and access changes.
3. On `main`, the workflow uploads `tfplan` for three days. The apply job uses that saved artifact after configured environment checks. If it expires, start a new run and review the new plan.

To inspect the same state locally, set `TF_STATE_BUCKET` in your shell to the bootstrap output and use an identity with access to that state. GitHub variables are separate from shell variables.

```bash
terraform -chdir=terraform init \
  -backend-config="bucket=${TF_STATE_BUCKET:?Set the bootstrap bucket name}" \
  -backend-config="region=${AWS_REGION}"
terraform -chdir=terraform validate
terraform -chdir=terraform output ecr_repository_urls
terraform -chdir=terraform output -raw github_actions_ecr_role_arn
aws eks update-kubeconfig --region "$AWS_REGION" \
  --name "$(terraform -chdir=terraform output -raw cluster_name)"
kubectl config current-context
kubectl get nodes
kubectl get pods -n kube-system
kubectl get pods -n argocd
```

The Kubernetes and Helm providers call `aws eks get-token`. Resolve identity, cluster access, or endpoint connectivity errors before installing applications. For local plans after bootstrap, use `-var='create_github_oidc_provider=false'` and the same overrides as CI.

### 4. Prepare images, data, and model access

**Publish images.** In each [service repository](../README.md#delivery-and-ownership), set `AWS_REGION` and `AWS_ROLE_ARN` using the **ECR** role output from step 3. Keep the Terraform administrator role out of service CI. Set the `HELM_REPO_TOKEN` secret for automated updates to the Helm repository, or update the tags manually. Confirm each referenced image exists in the target registry.

| ECR repository | Helm tag |
|---|---|
| `slm-devops/chat-ui` | `chatUi.tag` |
| `slm-devops/orchestrator` | `orchestrator.tag`, shared with the scanner worker |
| `slm-devops/sandbox-mcp` | `sandboxMcp.tag` |
| `slm-devops/slm-inference` | `slmInference.tag` unless `customImage` overrides it |

**Configure runtime dependencies.** Edit [Helm values](https://github.com/SLM-DevOps-Assistant/SLM-DevOps-Helm/blob/main/charts/slm-devops/values.yaml) for the target deployment. Replace the existing account registry, public URLs, and model endpoint. Align `externalSecrets.awsRegion` and both remote secret names with Terraform outputs.

| Dependency | Deployment requirement |
|---|---|
| PostgreSQL | Provide a reachable database and an async SQLAlchemy `DATABASE_URL` using `postgresql+asyncpg://`. The scanner worker requires a database. Without a resolved URL, relational persistence is disabled. |
| Inference | Set `config.llmBaseUrl` and `config.llmModel` to a reachable, approved endpoint and matching model. An empty URL selects `http://slm-inference:8080/v1`. The chart still deploys the inference pod when an external URL is selected. |
| GitLab and Docker Hub | The chart includes GitLab OAuth routing. Deploy an integrations MCP server separately and supply `INTEGRATIONS_MCP_URL` to the orchestrator for the corresponding tools. |
| Redis | Check for an existing default StorageClass. The chart creates a default encrypted `gp3` class and requests a 5 GiB Redis volume. Align `storageClass.create` and `storageClass.name` with the cluster. |

**Populate AWS Secrets Manager.** Terraform creates empty containers. Store JSON objects through your approved secret-management process. The External Secrets Operator reads the two configured ARNs and syncs them into Kubernetes every five minutes by default.

| Default secret | Application settings |
|---|---|
| `slm-devops/orchestrator` | `DATABASE_URL`, `SESSION_SECRET`, `TOKEN_ENCRYPTION_KEY`, `GITHUB_OAUTH_CLIENT_ID`, `GITHUB_OAUTH_CLIENT_SECRET`, and `LLM_API_KEY` as needed. Add GitLab OAuth credentials, `INTEGRATIONS_MCP_URL`, or the fallback `MCP_GITHUB_TOKEN` when applicable. |
| `slm-devops/slm-inference` | `DEEPSEEK_API_KEY` for the bundled proxy. Keep a valid JSON object available while the chart references this secret. |

Commit non-sensitive chart changes to the branch Argo CD tracks. Keep real secret values out of Git, workflow comments, and saved plans.

### 5. Start GitOps and discover the public address

The default installation enables Argo CD with a private ClusterIP service. Give Argo CD read access to the Helm repository if it is private. For a fork, update both the AppProject source allow-list and Application source URL.

```bash
kubectl apply -f ../SLM-DevOps-Helm/argocd/project.yaml
kubectl apply -f ../SLM-DevOps-Helm/argocd/application.yaml
kubectl -n argocd get application slm-devops
kubectl -n slm-devops get externalsecrets,pods,svc,pvc
kubectl -n slm-devops get ingress slm-devops-ingress
```

Wait for the first sync and the Ingress address. The controller creates an internet-facing ALB with IP targets and a 240-second idle timeout. The default Ingress has no host restriction. Use a controlled environment for initial setup and establish HTTPS before real sign-ins.

**Optional CloudFront.** Once the ALB exists, pass its DNS hostname without a scheme or path as `alb_origin_domain` and set `enable_cloudfront=true` in the Terraform configuration used by CI. Review and apply a second plan, then read `terraform -chdir=terraform output -raw cloudfront_url`. The current configuration uses HTTPS for viewers and HTTP to the public ALB. Direct ALB access remains possible. Review origin access and transport requirements before handling private code.

**Complete OAuth.** Set `config.frontendUrl` and `config.corsOrigins` to the final public origin. Set the callback values below in Helm and register the same URLs with the providers. Replace `<origin>` with the full scheme and host.

| Helm field | Callback URL |
|---|---|
| `config.githubOauthCallbackUrl` | `<origin>/api/v1/auth/github/callback` |
| `config.gitlabOauthCallbackUrl` | `<origin>/api/v1/auth/gitlab/callback` |

Commit these changes to the Helm repository and wait for Argo CD to reconcile. GitHub authenticates users into the hosted workspace. GitLab can then be connected for repository access.

## Operations

### Verify a release

```bash
kubectl -n argocd get application slm-devops
kubectl -n slm-devops get deploy,statefulset,pods,pvc
kubectl -n slm-devops rollout status deployment/langgraph-orchestrator
kubectl -n slm-devops get events --sort-by=.metadata.creationTimestamp
kubectl top nodes
```

Look for `Synced` and `Healthy`, ready workloads, and a bound Redis claim. To inspect the private Argo CD UI, run `kubectl -n argocd port-forward svc/argo-cd-argocd-server 8443:443` and open [localhost:8443](https://localhost:8443).

For an end-to-end check, sign in, ask about a known test repository, and confirm that the response streams. Run a test, reopen the saved thread, then trigger **Scan now** and check the report. Preview a generated file and cancel the commit dialog to exercise the approval flow without changing the repository.

### Troubleshooting

| Symptom | First checks |
|---|---|
| Plan skipped or missing artifact | Verify the three repository variables and dispatch on `main`. Only `main` uploads a saved plan. |
| ALB address missing | Inspect `kubectl -n slm-devops describe ingress slm-devops-ingress` and the load balancer controller pods in `kube-system`. Check subnet tags and webhook readiness. |
| `ImagePullBackOff` | Compare the registry, repository, and SHA in Git with the images retained in ECR. |
| Secret sync or container configuration error | Inspect `kubectl -n slm-devops get externalsecrets`. Check the remote names, JSON structure, region, and operator permissions without printing secret values. |
| OAuth redirect loop | Compare the public scheme and host, callback registrations, Helm URLs, and session secret across replicas. |
| Worker restarts or no scan results | Check `kubectl -n slm-devops logs deploy/scanner-worker --tail=80`, database connectivity, and sandbox readiness. |
| Slow or interrupted chat | Check inference reachability and time to first byte. CloudFront’s configured origin read timeout is 60 seconds, shorter than the ALB idle timeout. |
| GitLab connects but repository tools fail | Check the integrations MCP deployment and the orchestrator’s `INTEGRATIONS_MCP_URL`. |

### Rollback and rotation

For application rollback, confirm the previous SHA still exists in ECR, then revert the Helm tag change in Git. If it expired, rebuild the intended revision first. Argo CD self-healing can undo direct edits to live workloads. For infrastructure rollback, review a new Terraform plan from the reverted configuration, especially any resource replacement.

After rotating a Secrets Manager value, confirm synchronization and restart the affected deployments so environment variables reload. Coordinate session and token key changes with the application owner because existing sessions or stored provider connections may be affected.

## Teardown

> [!CAUTION]
> [teardown.sh](../scripts/teardown.sh) deletes the Argo CD application, Ingress, and namespace, waits 20 seconds, then runs `terraform destroy -auto-approve`. It ignores Kubernetes deletion errors. It also relies on local Terraform inputs. The script is destructive and does not pause for review.

1. Confirm the AWS account, kubeconfig context, state bucket, and variables match the intended environment. Preserve required data and images. ECR force deletion is enabled, the default secret recovery window is zero, and the chart’s gp3 reclaim policy is `Delete`.
2. Remove the Argo CD Application first to stop reconciliation. Verify the Ingress, ALB, related network interfaces, and application namespace are removed before deleting the controllers. The fixed sleep alone cannot confirm cleanup.
3. For a reviewed teardown, run `terraform -chdir=terraform plan -destroy -var='create_github_oidc_provider=false' -out=destroy.tfplan` with the original deployment overrides. Inspect the plan before applying it with `terraform -chdir=terraform apply destroy.tfplan`. This example assumes the bootstrap script owns the OIDC provider.
4. Check for resources outside Terraform state, including the bootstrap bucket, IAM role, shared OIDC provider, external PostgreSQL, and model endpoint. Preserve shared resources and state history according to the environment’s retention requirements.
