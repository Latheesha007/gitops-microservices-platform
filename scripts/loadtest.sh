#!/usr/bin/env bash
# Drives load at the api and records HPA scaling. Needs `hey` (brew install hey / sudo apt install hey).
set -euo pipefail
cd "$(dirname "$0")/.."
IP=$(terraform -chdir=terraform output -raw public_ip)
DURATION="${DURATION:-3m}"
CONCURRENCY="${CONCURRENCY:-50}"

kubectl -n apps get hpa api -w | tee hpa-watch.log &
WATCH_PID=$!
sleep 2
hey -z "$DURATION" -c "$CONCURRENCY" "http://$IP/api"
echo "Load finished; watching scale-down for 60s..."
sleep 60
kill "$WATCH_PID" 2>/dev/null || true
echo "HPA timeline saved to hpa-watch.log"
