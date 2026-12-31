# SLM DevOps Infrastructure

**Terraform · Amazon EKS · GitHub Actions · Helm · Argo CD**

[Architecture](#architecture) · [Run locally](#run-locally) · [AWS infrastructure](#aws-infrastructure) · [Deployment runbook](docs/deployment.md) · [Operations](docs/deployment.md#operations)

**Bimo Code** is a software engineering and DevOps assistant. A developer can connect a repository, ask why a build failed, run tests against the affected code, and review a proposed fix before opening a pull request. The platform also supports documentation, infrastructure reviews, and scheduled Trivy scans.

This repository provisions the **AWS environment** that makes the assistant available through a shared web application. Developers can also run the services on their own machines with **Docker Compose**. Both paths use the same FastAPI and LangGraph orchestration layer, so the model endpoint and deployment environment can change independently.

## Choose a deployment

| | Local workspace | Shared AWS environment |
|---|---|---|
| Best for | Developing agents, debugging tools, reproducing a test run | Browser access for a team, demonstrations, background jobs independent of a laptop |
| Entry point | Next.js at [localhost:3000](http://localhost:3000), typically `AUTH_MODE=none` | Application Load Balancer (ALB), optional CloudFront, GitHub sign-in |
| Runtime | Nine Compose services built or pulled on one host | Kubernetes workloads on private EKS worker nodes |
| Model | Configurable OpenAI-compatible endpoint, including the bundled DeepSeek proxy | Chart selects an external `forge-qwen2.5-coder-3b` endpoint. An in-cluster service is also available |
| Storage | PostgreSQL and Redis with named Docker volumes | Redis on encrypted gp3 storage. Supply PostgreSQL separately |
| Tools | GitHub, integrations, and sandbox MCP servers | GitHub and sandbox MCP servers. GitLab and Docker Hub tools need a separate integrations service |
| Updates | Rebuild containers from local sources | Service CI publishes images to ECR. Argo CD reconciles the Helm repository |
| Start here | [Compose quick start](#run-locally) | [AWS deployment runbook](docs/deployment.md) |

The AWS deployment moves builds, test execution, and scheduled scans off the developer’s workstation. Its availability still depends on the configured database and inference endpoint. A local deployment can also send prompts to an external model provider.

## Architecture

### From a repository question to a reviewed change

```mermaid
flowchart TD
    Dev["Developer"] --> UI["Bimo Code · Next.js"]
    UI <-->|"Chat and streamed results"| API["FastAPI · LangGraph supervisor"]
    API --> Agents["Code Analyst · Test and Debug · Documentation · DevOps"]
    Agents --> Model["OpenAI-compatible model endpoint"]
    Agents --> Git["GitHub MCP · repository and CI context"]
    Agents --> Tools["Integrations MCP · GitLab and Docker Hub"]
    Agents --> Sandbox["Sandbox MCP · analysis, tests and Trivy"]
    API --> Redis["Redis · graph checkpoints"]
    API --> DB["PostgreSQL · users, threads, projects and scans"]
    Worker["Scanner worker"] --> DB
    Worker --> Sandbox
    UI -->|"Approved file and branch"| Commit["Commit API"]
    Commit --> Git
    Commit --> Tools
```

1. **Gather context.** A developer pastes a repository or pull request URL into chat. The supervisor routes the request to a specialist, or the developer selects one directly.
2. **Check the evidence.** Model Context Protocol (MCP) servers expose repository operations and tools. For a failing Python test, the agent can inspect the change and ask the sandbox to run pytest. Other checks include Semgrep, Ruff, Maven, and Gradle.
3. **Review the result.** The UI streams progress and displays generated files. The developer chooses **Commit File**, checks the branch and message, then selects **Confirm & Commit** to submit that file. Opening a pull request or merge request is optional.
4. **Run scheduled checks.** A separate worker polls for due scans, invokes Trivy through the sandbox, and stores findings and remediation reports. This work can continue after the browser closes.

The diagram shows the full application. The deployment table identifies which dependencies each environment supplies.

### Small-model research

The project investigates whether specialized small language models can support software engineering under limited compute budgets. Keeping inference behind an API lets the team compare base and fine-tuned models, quantization levels, and prompt strategies against the same repository task.

For a reproducible comparison, record the repository commit, test command, model and adapter revision, precision, prompt version, tool settings, and deployment path. Report test pass rate and coverage alongside time to first token, total latency, tokens, memory, and cost per task. Separate model time from sandbox execution and network latency when comparing local and cloud runs. Training, benchmarking, and model weights are managed outside this Terraform stack.

## Run locally

Use Docker Engine with Compose v2 from the **parent development workspace**. A checkout of this infrastructure repository alone contains only the AWS configuration and scripts. The workspace needs `docker-compose.yml`, `Dockerfile.mcp`, and the `chat_ui/`, `agent_orchestrator/`, `mock_slm/`, `sandbox_mcp/`, and `integrations_mcp/` build contexts.

```bash
# Run beside docker-compose.yml. Keep existing developer settings.
cp -n agent_orchestrator/.env.example agent_orchestrator/.env
cp -n mock_slm/.env.example mock_slm/.env
```

For the bundled proxy, set the following in `agent_orchestrator/.env`. The hostname is the Compose service name because the orchestrator runs inside a container.

```dotenv
AUTH_MODE=none
FRONTEND_URL=http://localhost:3000
LLM_BASE_URL=http://mock-slm:8080/v1
LLM_MODEL=deepseek-chat
```

Set `DEEPSEEK_API_KEY` in `mock_slm/.env` for proxy requests. For a model served on the Docker host, use `http://host.docker.internal:<port>/v1` and set `LLM_MODEL` and `LLM_API_KEY` for that server. Compose still starts the proxy as a health dependency. Configure provider OAuth credentials in the orchestrator environment for private repositories.

```bash
docker compose config --quiet
docker compose up -d --build
docker compose ps
curl -fsS http://localhost:8000/health
```

Open [Bimo Code](http://localhost:3000) once services are healthy. Ask a short question to verify inference, then run a test against a known repository to verify tool access. A passing health check alone does not exercise either path.

| Compose services | Default host ports |
|---|---|
| `chat-ui`, `agent-orchestrator`, `scanner-worker` | 3000, 8000, no worker listener |
| `mock-slm`, `github-mcp`, `sandbox-mcp`, `integrations-mcp` | 8080, 8082, 8083, 8084 |
| `postgres`, `redis` | 5433 mapped to 5432, 6379 |

Use `docker compose logs --tail=100 agent-orchestrator scanner-worker` to investigate failures. Stop with `docker compose down` to retain data and Java/Trivy caches. The development file publishes database and tool ports and uses local credentials. Keep it on a trusted development host.

## AWS infrastructure

```mermaid
flowchart TB
    User["Browser"] -->|"Direct entry"| ALB
    User -.->|"Optional HTTPS"| CF["CloudFront"]
    CF -->|"HTTP origin"| ALB
    subgraph VPC["VPC · 10.0.0.0/16 · two availability zones"]
        subgraph Public["Public subnets"]
            ALB["Application Load Balancer"]
            NAT["Shared NAT gateway"]
        end
        subgraph Private["Private subnets · EKS workers"]
            UI["chat-ui · 3000"] --> API["langgraph-orchestrator · 8000"]
            API --> Services["Redis · MCP servers · inference service"]
            RedisDisk["gp3 volume"] --- Services
            ESO["External Secrets Operator"] --> K8s["Kubernetes Secrets"]
            Argo["Argo CD"] -->|"Reconcile"| Apps["Application workloads"]
        end
        ALB -->|"/"| UI
        ALB -->|"Provider OAuth routes"| API
        API --> NAT
    end
    NAT --> External["Git providers and external inference"]
    ESO --> SM["AWS Secrets Manager"]
    Argo --> Repo["Helm repository · main"]
```

The chart’s Ingress sends `/api/v1/auth/github` and `/api/v1/auth/gitlab` directly to FastAPI. Other paths go to Next.js, which proxies chat requests to the internal orchestrator. The AWS Load Balancer Controller creates the ALB from that Ingress **after** application deployment. This ordering determines when the public hostname becomes available for OAuth and CloudFront.

### Terraform modules

[Root composition](terraform/main.tf) · [Inputs](terraform/variables.tf) · [Outputs](terraform/outputs.tf) · [Providers](terraform/providers.tf) · [Version constraints and backend](terraform/versions.tf)

| Module | Responsibility and defaults |
|---|---|
| [VPC](terraform/modules/vpc/main.tf) | `eu-west-1a` and `eu-west-1b`. Public `10.0.1.0/24` and `10.0.2.0/24`, private `10.0.11.0/24` and `10.0.12.0/24`. One NAT gateway serves both zones. |
| [EKS](terraform/modules/eks/main.tf) | `slm-devops-eks`, Kubernetes `1.33`, public and private API endpoints. Two On-Demand `m7i-flex.large` nodes desired, minimum one and maximum three. Includes CoreDNS, kube-proxy, VPC CNI network policy support, and EBS CSI. |
| [ECR](terraform/modules/ecr/main.tf) | Private `slm-devops/` repositories for `chat-ui`, `orchestrator`, `sandbox-mcp`, and `slm-inference`. Scan on push, mutable tags, five images retained per repository. The worker uses the orchestrator image. |
| [GitHub OIDC](terraform/modules/github_oidc/main.tf) | Federated ECR publishing role. The [root trust patterns](terraform/main.tf) match `main` across the configured GitHub organization. Push permissions target the managed repositories. |
| [Secrets](terraform/modules/secrets/main.tf) | Creates `slm-devops/orchestrator` and `slm-devops/slm-inference`. Operators supply secret values separately. |
| [Cluster add-ons](terraform/modules/addons/main.tf) | Installs the load balancer controller and Metrics Server first. External Secrets Operator and optional Argo CD follow once the controller webhook is ready. |
| [CloudFront](terraform/modules/cloudfront/main.tf) | Disabled by default. Redirects viewers to HTTPS, disables caching, and uses HTTP to the ALB origin. |

### Delivery and ownership

```mermaid
flowchart LR
    Infra["Infrastructure PR"] --> Plan["Format, validate and plan"]
    Plan --> Gate["main · production environment"]
    Gate --> TF["Terraform apply"]
    TF --> AWS["AWS resources and controllers"]
    CI["Service CI"] --> ECR["ECR images"]
    CI -->|"Update SHA tag"| Git["Helm values on main"]
    Git --> Argo["Argo CD"]
    Argo --> Pods["EKS workloads"]
    Pods -->|"Pull images"| ECR
```

- **Infrastructure** changes go through the [Terraform workflow](.github/workflows/terraform.yml). S3 stores encrypted, versioned state with a native lockfile.
- **Application releases** come from [Chat UI](https://github.com/SLM-DevOps-Assistant/Chat-UI-Assistant), [LangGraph Orchestrator](https://github.com/SLM-DevOps-Assistant/LangGraph-Agent-Orchestrator), [Sandbox MCP](https://github.com/SLM-DevOps-Assistant/Sandbox-MCP-Server), and [SLM Mock](https://github.com/SLM-DevOps-Assistant/SLM-Mock). Their workflows publish images and can update individual Helm tags.
- **Cluster workloads** live in [SLM-DevOps-Helm](https://github.com/SLM-DevOps-Assistant/SLM-DevOps-Helm). Argo CD tracks `main`, corrects drift, and prunes removed resources in the `slm-devops` application. An ordinary image release requires no Terraform apply.

### Capacity and trust boundaries

The default CPU cluster can call an external model without reserving GPU capacity. Enabling `enable_gpu_node_group` adds a tainted `g4dn.xlarge` group with **zero desired nodes** and a maximum of one. To serve a model on it, arrange capacity, GPU device support, a compatible inference image and probes, and the chart’s GPU settings. The node group alone does not start a model.

Private workers use IMDSv2 with hop limit one. The chart restricts sandbox ingress to the orchestrator and scanner worker, and permits DNS and public HTTPS egress with address exclusions. Review model endpoints before sending private code. The EKS API remains publicly reachable with authentication, and a single NAT gateway is a shared dependency for outbound traffic.

For a new installation, start with the [AWS deployment runbook](docs/deployment.md). It covers account-specific defaults, the two GitHub roles, secret configuration, first sync, operational checks, and cleanup.
