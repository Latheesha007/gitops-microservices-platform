#!/usr/bin/env bash
# Fetches the k3s kubeconfig from the instance and points it at the Elastic IP.
set -euo pipefail
cd "$(dirname "$0")/.."
IP=$(terraform -chdir=terraform output -raw public_ip)
KEY="${SSH_KEY:-$HOME/.ssh/id_ed25519}"
SSH_OPTS=(-i "$KEY" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5)

echo "Waiting for k3s on $IP (first boot takes ~2 minutes)..."
for _ in $(seq 1 40); do
  if ssh "${SSH_OPTS[@]}" "ubuntu@$IP" 'test -f /etc/rancher/k3s/k3s.yaml' 2>/dev/null; then
    ssh "${SSH_OPTS[@]}" "ubuntu@$IP" 'cat /etc/rancher/k3s/k3s.yaml' | sed "s/127.0.0.1/$IP/" > kubeconfig
    chmod 600 kubeconfig
    echo "Wrote ./kubeconfig. Now run:"
    echo "  export KUBECONFIG=$PWD/kubeconfig && kubectl get nodes"
    exit 0
  fi
  sleep 10
done
echo "Timed out waiting for k3s. Check: ssh ubuntu@$IP 'sudo cloud-init status; sudo journalctl -u k3s'" >&2
exit 1
