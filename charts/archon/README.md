# Archon Helm Chart

This chart deploys the Archon services to Kubernetes (tested for AWS EKS). All configuration lives in `values.yaml` so cluster operators do not need to modify template files.

## Components
- `archon-server` – FastAPI backend, crawling, Socket.IO.
- `archon-mcp` – Lightweight MCP server that proxies to the API.
- `archon-agents` – Optional AI agents/reranking service.
- `archon-agent-work-orders` – Optional workflow microservice.
- `archon-frontend` – Vite/React UI.

Enable or disable optional services through `components.<service>.enabled`.

## Prerequisites
- Helm 3.12+ and kubectl configured for your EKS cluster.
- Supabase project URL and service key (self-hosted or cloud). The chart requires `global.supabase.url` and either `global.supabase.serviceKey` or `global.supabase.existingSecret`.
- Container images stored in a registry you can pull from EKS (private ECR, GHCR, or another private registry). AWS Marketplace Supabase is not required; publishing self-hosted images avoids extra purchases.
- Optional: AWS Load Balancer Controller if you enable ingress resources.

## Publishing images
Many enterprise AWS accounts restrict marketplace use and image pulls. Build the images locally or in CI and push them to a registry you control:

```bash
# Example: push to ECR
aws ecr create-repository --repository-name archon-server
aws ecr create-repository --repository-name archon-mcp
aws ecr create-repository --repository-name archon-agents
aws ecr create-repository --repository-name archon-agent-work-orders
aws ecr create-repository --repository-name archon-frontend

# Build and push (repeat per component)
docker build -t <account>.dkr.ecr.<region>.amazonaws.com/archon-server:latest -f python/Dockerfile.server python
aws ecr get-login-password --region <region> | docker login --username AWS --password-stdin <account>.dkr.ecr.<region>.amazonaws.com
docker push <account>.dkr.ecr.<region>.amazonaws.com/archon-server:latest
```

Reference the pushed repositories in `values.yaml` under `components.<service>.image.repository` and set `global.imageRegistry` if you share a single registry prefix.

## Quickstart
1. **Namespace and secrets (works without cluster-admin):**
   ```bash
   kubectl create namespace archon
   kubectl create secret generic archon-supabase \
     --from-literal=SUPABASE_SERVICE_KEY=<service-key> \
     -n archon

   kubectl create secret generic archon-credentials \
     --from-literal=OPENAI_API_KEY=<openai-key> \
     --from-literal=LOGFIRE_TOKEN=<optional> \
     --from-literal=ANTHROPIC_API_KEY=<optional> \
     --from-literal=GITHUB_PAT_TOKEN=<optional> \
     --from-literal=CLAUDE_CODE_OAUTH_TOKEN=<optional> \
     -n archon
   ```

2. **Prepare a values file** (`my-values.yaml`):
   ```yaml
   global:
     imageRegistry: <account>.dkr.ecr.<region>.amazonaws.com
     supabase:
       url: https://your-supabase-project.supabase.co
       existingSecret: archon-supabase
     credentials:
       create: false
       secretName: archon-credentials
     serviceAccount:
       create: false  # use a pre-created service account if RBAC is restricted
     imagePullSecrets:
       - name: regcred

   components:
     server:
       image:
         repository: archon-server
         tag: latest
     mcp:
       image:
         repository: archon-mcp
         tag: latest
     agents:
       enabled: true
       image:
         repository: archon-agents
     agentWorkOrders:
       enabled: false
     frontend:
       image:
         repository: archon-frontend
       ingress:
         enabled: true
         className: alb
         hosts:
           - host: archon.example.com
             paths:
               - path: /
                 pathType: Prefix
   ```

3. **Install or upgrade**:
   ```bash
   helm upgrade --install archon charts/archon -n archon -f my-values.yaml
   ```

4. **Verify**:
   ```bash
   kubectl get pods -n archon
   kubectl get svc -n archon
   ```

## Configuration highlights
- **Supabase**: `global.supabase.url` is required. Provide `global.supabase.serviceKey` or `global.supabase.existingSecret` to avoid storing keys in git.
- **Credentials**: Set `global.credentials.create` to `false` when pointing to an existing secret. Keys are optional and only injected when set.
- **Images**: Each component has independent image settings. Use `global.imageRegistry` to prepend a registry hostname for all images.
- **Optional services**: Toggle `components.agents.enabled` and `components.agentWorkOrders.enabled` independently.
- **Ingress**: Enable per component under `components.<service>.ingress`. The chart never forces LoadBalancer services, which keeps it compatible with restricted AWS accounts.
- **Pod controls**: Override `global.nodeSelector`, `tolerations`, `affinity`, and `topologySpreadConstraints` for EKS placement. Use `global.serviceAccount.create=false` when you must bind to an existing IAM role for service accounts (IRSA).

## Troubleshooting
- Pods stuck in `ImagePullBackOff`: confirm the `image.repository`, `global.imageRegistry`, and `imagePullSecrets` match your private registry permissions.
- Pods restarting with configuration errors: verify `global.supabase.url` and the Supabase service key secret. The chart will fail rendering if these are missing to avoid silent misconfiguration.
- Agents not responding: ensure `components.server.env.agentsEnabled=true` and `components.agents.enabled=true` so both the API and MCP services expect the agents backend.
- Frontend cannot reach the API: set `components.frontend.env.viteApiUrl` to the ingress hostname (e.g., `https://archon.example.com`) or expose both services through a shared DNS name with distinct paths.
- Load balancer provisioning denied: on restricted accounts use `ClusterIP`/`NodePort` services and port-forward with `kubectl port-forward svc/<service> <local-port>:<service-port>`.
