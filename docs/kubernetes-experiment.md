# Service selector failure experiment

Use only a disposable Kubernetes cluster, never a shared production context. Confirm the current context before proceeding.

```sh
kubectl config current-context
kubectl apply -f k8s/lab.yaml
kubectl -n failure-lab rollout status deployment/web --timeout=120s
kubectl -n failure-lab get endpointslices -l kubernetes.io/service-name=web
kubectl -n failure-lab patch service web -p '{"spec":{"selector":{"app":"missing"}}}'
kubectl -n failure-lab get endpointslices -l kubernetes.io/service-name=web
kubectl -n failure-lab patch service web -p '{"spec":{"selector":{"app":"web"}}}'
kubectl -n failure-lab get endpointslices -l kubernetes.io/service-name=web
```

Wait for controller reconciliation between observations. Expected: ready endpoints disappear and return while the workload stays running. Verify with an in-cluster HTTP client; record actual outputs. Clean up only the lab namespace with kubectl delete namespace failure-lab. This experiment is not yet live-validated. KVM, LXD and OVS remain future work.
