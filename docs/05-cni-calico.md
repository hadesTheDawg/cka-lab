# 05 — Install the CNI (Calico)

Run on **cka-cp1** as the `cka` user.
Docs: <https://docs.tigera.io/calico/latest/getting-started/kubernetes/self-managed-onprem/onpremises>

```bash
CALICO_VERSION=v3.31.0      # match lab.env; check the latest release first
```

## 1. Tigera operator

```bash
kubectl create -f "https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VERSION}/manifests/tigera-operator.yaml"
kubectl get pods -n tigera-operator
```
(Use `create`, not `apply` — the CRDs are too large for client-side apply annotations.)

## 2. Installation resource — with OUR pod CIDR

```bash
curl -fsSLO "https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VERSION}/manifests/custom-resources.yaml"
grep -n cidr custom-resources.yaml                         # default is 192.168.0.0/16
sed -i 's#192.168.0.0/16#10.244.0.0/16#' custom-resources.yaml
grep -n cidr custom-resources.yaml                         # must equal kubeadm podSubnet
kubectl create -f custom-resources.yaml
```

## 3. Wait for it

```bash
watch kubectl get tigerastatus          # all AVAILABLE=True
kubectl get pods -n calico-system -o wide
kubectl get nodes                       # cka-cp1 Ready
kubectl get pods -n kube-system         # coredns Running
```

## Alternative to try later: Flannel

On a fresh cluster (after reverting to the `10-k8s-prereqs` snapshot) you can practise with Flannel
instead — it's a single manifest and defaults to `10.244.0.0/16`:
```bash
kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml
```
Note Flannel does **not** enforce NetworkPolicy — a good thing to know for the exam.

Next: [06-join-workers.md](06-join-workers.md)
