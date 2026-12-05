# 07 — Verify the cluster

On **cka-cp1** (or laptop with the lab kubeconfig).

## Components

```bash
kubectl get nodes -o wide
kubectl get pods -A -o wide
kubectl get --raw='/readyz?verbose' | tail -5
kubectl cluster-info
```

## Workload + Service across nodes

```bash
kubectl create deployment web --image=nginx --replicas=3
kubectl rollout status deploy/web
kubectl get pods -o wide                  # spread over cka-w1..w3
kubectl expose deployment web --port=80 --type=NodePort
kubectl get svc web                       # note the NodePort (3xxxx)
curl -s http://cka-w1:<nodeport> | head -4   # from laptop or any node
```

## DNS

```bash
kubectl run dns --image=busybox:1.36 --rm -it --restart=Never -- nslookup web.default.svc.cluster.local
kubectl run dns --image=busybox:1.36 --rm -it --restart=Never -- nslookup kubernetes.default
```

## NetworkPolicy is enforced (Calico)

```bash
cat <<'EOF' | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: { name: deny-all-ingress }
spec:
  podSelector: {}
  policyTypes: [Ingress]
EOF
kubectl run t --image=busybox:1.36 --rm -it --restart=Never -- wget -qO- -T 3 web   # times out
kubectl delete networkpolicy deny-all-ingress
kubectl run t --image=busybox:1.36 --rm -it --restart=Never -- wget -qO- -T 3 web   # works
```

## Clean up & snapshot

```bash
kubectl delete svc,deploy web
```
```bash
# on gmk
./scripts/lab.sh stop all && ./scripts/lab.sh snapshot 20-cluster-ready && ./scripts/lab.sh start all
```

🎉 Cluster done. Next: [09-addons.md](09-addons.md), then [10-exam-prep.md](10-exam-prep.md).
