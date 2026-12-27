#!/usr/bin/env bash
set -euo pipefail
# Creates and removes a uniquely named disposable kind cluster; never uses the active context.
name="failure-lab-$$"
cfg=$(mktemp)
cleanup() { kind delete cluster --name "$name" >/dev/null 2>&1 || true; rm -f "$cfg"; }
trap cleanup EXIT
kind create cluster --name "$name" --kubeconfig "$cfg" --wait 120s
k() { kubectl --kubeconfig "$cfg" --namespace failure-lab "$@"; }
k apply -f k8s/lab.yaml
k rollout status deployment/web --timeout=180s
ready() { k get endpointslices -l kubernetes.io/service-name=web -o json | python3 -c 'import json,sys; print(sum(e.get("conditions",{}).get("ready") is True for s in json.load(sys.stdin)["items"] for e in s.get("endpoints",[])))'; }
wait_count() { for i in $(seq 1 30); do if [ "$(ready)" = "$1" ]; then return 0; fi; sleep 2; done; return 1; }
wait_count 1
k patch service web -p '{"spec":{"selector":{"app":"missing"}}}'
wait_count 0
k patch service web -p '{"spec":{"selector":{"app":"web"}}}'
wait_count 1
echo "Verified ready endpoint disappearance and recovery"
