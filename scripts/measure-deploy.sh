#!/usr/bin/env bash
# Run IMMEDIATELY after `git push` of a change under services/. Measures push -> new pod Ready.
set -euo pipefail
START=$(date +%s)
TAG=$(git rev-parse --short=7 HEAD)
echo "Waiting for api image tag $TAG to roll out..."
until kubectl -n apps get deploy api -o jsonpath='{.spec.template.spec.containers[0].image}' | grep -q ":$TAG"; do
  sleep 3
done
kubectl -n apps rollout status deploy/api --timeout=300s
echo "Push -> new pod Ready: $(( $(date +%s) - START )) seconds"
