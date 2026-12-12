# GitOps Microservices Platform on Kubernetes (AWS)

Two containerized microservices on a single-node **k3s** cluster on AWS, provisioned with **Terraform**, packaged with **Helm**, delivered by **ArgoCD**, built by **GitHub Actions** (test → build → Trivy → push), and monitored with **Prometheus + Grafana**.

```
git push ─▶ GitHub Actions: test ─▶ build ─▶ Trivy ─▶ push to GHCR ─▶ commit new tag to envs/dev/
                                                                              │
                         ArgoCD (in cluster) watches this repo ◀──────────────┘
                                   │ syncs
                                   ▼
        namespace "apps" (PSA: restricted, default-deny NetworkPolicies)
          api (HPA 1→4) ◀── worker          Prometheus ◀─ ServiceMonitors ─ Grafana
```

## Layout
| Path | Purpose |
|---|---|
| `services/api`, `services/worker` | FastAPI services (`/healthz`, `/readyz`, `/metrics`), non-root Dockerfiles, pytest tests |
| `terraform/` | EC2 + Elastic IP + security group; k3s installed through `user_data` |
| `charts/microservice/` | One reusable chart: Deployment, Service, Ingress, HPA, ServiceMonitor, ServiceAccount |
| `envs/dev/` | Per-service values; CI rewrites `image.tag` here |
| `argocd/` | ArgoCD `Application`s (api, worker, security, monitoring-rules) with automated sync |
| `monitoring/` | kube-prometheus-stack values + `PrometheusRule` (4 alerts) |
| `k8s-security/` | Namespace with Pod Security `restricted`, NetworkPolicies, RBAC |
| `.github/workflows/ci.yaml` | CI pipeline |
| `scripts/` | configure, kubeconfig, bootstrap, port-forward, load test, deploy timing |

## Prerequisites
AWS CLI (configured), Terraform ≥ 1.5, kubectl, Helm, Git, an SSH key (`~/.ssh/id_ed25519`), a GitHub account, and `hey` for load testing.

## Run it

### 1. Create the GitHub repo and push
```bash
scripts/configure.sh <your-github-username>     # fills in image names and repo URLs
git init -b main && git add . && git commit -m "initial commit"
# create an empty PUBLIC repo named gitops-platform on GitHub, then:
git remote add origin https://github.com/<you>/gitops-platform.git
git push -u origin main
```
Public repo = ArgoCD can clone it without credentials. In the repo's **Settings → Actions → General → Workflow permissions**, choose **Read and write permissions** (the pipeline commits image tags).

The first push triggers the pipeline. When it finishes, go to your GitHub profile → **Packages**, open `gitops-api` and `gitops-worker`, and set **Package settings → Change visibility → Public** so the cluster can pull them without an image pull secret.

### 2. Provision AWS
```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars    # set my_ip_cidr to $(curl -s https://checkip.amazonaws.com)/32
terraform init && terraform apply
cd ..
scripts/get-kubeconfig.sh
export KUBECONFIG=$PWD/kubeconfig
kubectl get nodes
```

### 3. Bootstrap the cluster
```bash
scripts/bootstrap.sh
kubectl -n apps get pods      # api + worker come up once the CI-built images exist
```

### 4. Use it
```bash
scripts/port-forward.sh       # in a second terminal
curl http://$(terraform -chdir=terraform output -raw public_ip)/api
```
ArgoCD https://localhost:8080 (user `admin`) · Grafana http://localhost:3000 (user `admin`) · Prometheus http://localhost:9090. Passwords are printed at the end of `bootstrap.sh`.

## Collect your evidence (use your own numbers on the resume)
1. **HPA 1 → 4 replicas:** `scripts/loadtest.sh` runs `hey` for 3 minutes and records `kubectl get hpa -w` to `hpa-watch.log`. Screenshot the output and the Grafana "Kubernetes / Compute Resources / Namespace (Pods)" dashboard.
2. **Push → deployed time:** edit something under `services/`, `git push`, then immediately run `scripts/measure-deploy.sh`. Repeat 3 times and record the results.
3. **Alerts:** `for i in $(seq 200); do curl -s -o /dev/null http://<IP>/api/error; done` should trigger `HighErrorRate` (Prometheus → Alerts). Scale the deployment to 0 for `ServiceDown`.
4. **Security checks:**
   - `kubectl -n apps run test --image=busybox --rm -it -- sh` is rejected by Pod Security (restricted).
   - From the worker, `api` is reachable, but other egress is blocked by NetworkPolicy.

| Metric | My measurement |
|---|---|
| HPA max replicas reached under load | _fill in_ |
| Time to reach max replicas | _fill in_ |
| Push → new pod Ready (avg of 3) | _fill in_ |

## Alerts (`monitoring/rules/prometheus-rules.yaml`)
`ServiceDown`, `HighErrorRate`, `PodCrashLooping`, `HighCPU`. Alertmanager is disabled to save memory; set `alertmanager.enabled: true` in `monitoring/kube-prometheus-stack-values.yaml` to route notifications.

## Cost and cleanup
A `t3.large` costs roughly $2/day plus the Elastic IP. **Destroy when you're done:**
```bash
cd terraform && terraform destroy
```

## Troubleshooting
- **Pods `ImagePullBackOff`:** the CI pipeline hasn't pushed images yet, or the GHCR packages are still private.
- **Pipeline fails at Trivy:** a HIGH/CRITICAL finding with an available fix. Bump the base image or dependency version. That failure is the gate working as intended.
- **`update-manifests` job can't push:** enable read/write workflow permissions (step 1).
- **ArgoCD says `ServiceMonitor` CRD missing:** `kube-prometheus-stack` must be installed first (`bootstrap.sh` does this). Re-sync after.
- **Out of memory on `t3.medium`:** use `t3.large`, or disable Grafana in the monitoring values.
