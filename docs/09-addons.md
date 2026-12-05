# 09 — Add-ons the CKA curriculum assumes

Install these on top of the `20-cluster-ready` snapshot, then snapshot again (`30-addons`).
Versions move fast — check each project's release page before pasting a version.

## Helm (on cka-cp1)

Follow <https://helm.sh/docs/intro/install/> (apt repo or install script), then:
```bash
helm version
```

## metrics-server (`kubectl top`, HPA)

Two ways — do the **second** at least once, it teaches kubelet serving certs + CSR approval:

**Quick (lab only):**
```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl -n kube-system patch deploy metrics-server --type=json \
  -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
```

**Proper:** on every node add `serverTLSBootstrap: true` to `/var/lib/kubelet/config.yaml`,
`sudo systemctl restart kubelet`, then approve the serving CSRs:
```bash
kubectl get csr
kubectl certificate approve <csr-name> ...
```
Then install metrics-server without the insecure flag.

```bash
kubectl top nodes
kubectl top pods -A
```

## Dynamic storage: local-path-provisioner

A StorageClass so PVCs bind automatically (<https://github.com/rancher/local-path-provisioner>):
```bash
kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/<version>/deploy/local-path-storage.yaml
kubectl get sc
kubectl patch sc local-path -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
```

## Gateway API (CRDs + an implementation)

```bash
kubectl apply --server-side -f https://github.com/kubernetes-sigs/gateway-api/releases/download/<version>/standard-install.yaml
kubectl get crd | grep gateway
```
Then install one controller, e.g. NGINX Gateway Fabric or Envoy Gateway (both via Helm — see their
docs). That gives you a `GatewayClass` to practise `Gateway` + `HTTPRoute`.

> ingress-nginx was retired by Kubernetes SIG Network in 2026. For Ingress practice use an
> Ingress-capable controller that's still maintained (e.g. Traefik, or NGINX Gateway Fabric's
> sibling NGINX Ingress Controller). Learn the `Ingress` resource anyway — it's still in the curriculum.

## Snapshot

```bash
# on gmk
./scripts/lab.sh stop all && ./scripts/lab.sh snapshot 30-addons && ./scripts/lab.sh start all
```
