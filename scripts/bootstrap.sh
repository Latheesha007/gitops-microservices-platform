#!/usr/bin/env bash
# One-time cluster bootstrap: namespaces, ArgoCD, monitoring stack, then hand over to GitOps.
set -euo pipefail
cd "$(dirname "$0")/.."
ARGOCD_VERSION="${ARGOCD_VERSION:-stable}"

echo "==> Namespace 'apps' (with Pod Security 'restricted')"
kubectl apply -f k8s-security/namespace.yaml

echo "==> Installing ArgoCD ($ARGOCD_VERSION)"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd --server-side --force-conflicts \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s

echo "==> Making ArgoCD poll Git every 60s (default is 180s)"
kubectl -n argocd patch configmap argocd-cm --type merge -p '{"data":{"timeout.reconciliation":"60s"}}'
kubectl -n argocd rollout restart statefulset argocd-application-controller || true
kubectl -n argocd rollout restart deploy argocd-repo-server || true

echo "==> Installing kube-prometheus-stack"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
helm repo update >/dev/null
helm upgrade --install kps prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace \
  -f monitoring/kube-prometheus-stack-values.yaml \
  --wait --timeout 15m

echo "==> Registering ArgoCD Applications"
kubectl apply -f argocd/

echo
echo "Done. Next:"
echo "  scripts/port-forward.sh        # ArgoCD :8080, Grafana :3000, Prometheus :9090"
echo "  ArgoCD admin password:  kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo"
echo "  Grafana admin password: kubectl -n monitoring get secret kps-grafana -o jsonpath='{.data.admin-password}' | base64 -d; echo"
