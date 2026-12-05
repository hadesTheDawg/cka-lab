# 06 — Join the workers

## 1. Get a join command (cka-cp1)

```bash
sudo kubeadm token create --print-join-command
```
Copy it to your clipboard only — **do not save it in the repo.**

## 2. Join (on cka-w1, cka-w2, cka-w3)

```bash
ssh cka-w1
sudo kubeadm join k8s-api.cka-practice.local:6443 --token <token> \
     --discovery-token-ca-cert-hash sha256:<hash>
```

Understand what happened:
```bash
sudo ls /etc/kubernetes/            # kubelet.conf, pki/ca.crt — no manifests/ content on workers
sudo systemctl status kubelet --no-pager
sudo crictl ps                      # kube-proxy, calico-node
```

## 3. Verify & label (cka-cp1)

```bash
kubectl get nodes -o wide
for n in cka-w1 cka-w2 cka-w3; do kubectl label node "$n" node-role.kubernetes.io/worker=; done
kubectl get nodes
```

Expected:
```
NAME      STATUS   ROLES           VERSION
cka-cp1   Ready    control-plane   v1.35.x
cka-w1    Ready    worker          v1.35.x
cka-w2    Ready    worker          v1.35.x
cka-w3    Ready    worker          v1.35.x
```

## 4. (Optional) kubectl from your laptop

```bash
mkdir -p ~/.kube
scp cka-cp1:.kube/config ~/.kube/cka-practice.config    # outside the repo!
export KUBECONFIG=~/.kube/cka-practice.config
kubectl get nodes
```
Works because the server URL is `k8s-api.cka-practice.local:6443` and your laptop's `/etc/hosts` has it.

Next: [07-verify.md](07-verify.md)
