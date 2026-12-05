# 08 — Snapshots & resetting

The lab is meant to be broken. Snapshots make that cheap.
All commands run on **gmk** as root in the repo directory. Snapshots are internal qcow2
snapshots, so VMs must be **stopped** (the script refuses otherwise).

## Snapshot ladder

| Name | Taken after | Revert to it to… |
|---|---|---|
| `00-clean-os` | [02](02-create-vms.md) | redo node prep (runtime, packages) |
| `10-k8s-prereqs` | [03](03-node-prep.md) | redo `kubeadm init` / CNI / join — **most useful** |
| `20-cluster-ready` | [07](07-verify.md) | get a working cluster back after a drill |

```bash
./scripts/lab.sh stop all
./scripts/lab.sh snapshot 20-cluster-ready      # create (all nodes)
./scripts/lab.sh snapshots                      # list
./scripts/lab.sh revert 10-k8s-prereqs          # roll back (all nodes)
./scripts/lab.sh revert 20-cluster-ready cka-w2 # one node only
./scripts/lab.sh rmsnap old-name
./scripts/lab.sh start all
```

> Revert the **whole cluster** together unless you know why you're not — a control plane from one
> snapshot and workers from another will disagree about certificates/tokens.

## Reset with kubeadm instead (exam-relevant skill)

Practise tearing down without snapshots too:
```bash
# on each worker, then the control plane
sudo kubeadm reset -f
sudo rm -rf /etc/cni/net.d ~/.kube
sudo iptables -F && sudo iptables -t nat -F && sudo iptables -X     # kubeadm reset doesn't clean these
sudo ipvsadm --clear 2>/dev/null || true
```

## Rebuild one VM from nothing

```bash
./scripts/lab.sh destroy cka-w3     # deletes its disk
./scripts/lab.sh prepare            # recreates missing disk + seed
./scripts/lab.sh start cka-w3
```
On the cluster: `kubectl delete node cka-w3`, then do [03](03-node-prep.md) + [06](06-join-workers.md) for it.

## Remove the lab entirely

```bash
./scripts/lab.sh destroy all
rm -rf /var/lib/cka-lab
```
