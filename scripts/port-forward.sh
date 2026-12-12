#!/usr/bin/env bash
# ArgoCD -> https://localhost:8080 | Grafana -> http://localhost:3000 | Prometheus -> http://localhost:9090
trap 'kill 0' EXIT
kubectl -n argocd port-forward svc/argocd-server 8080:443 &
kubectl -n monitoring port-forward svc/kps-grafana 3000:80 &
kubectl -n monitoring port-forward svc/kps-kube-prometheus-stack-prometheus 9090:9090 &
wait
