# 00 — Lab architecture

## Topology

```
                          LAN 192.168.1.0/24
  ┌────────────┬────────────┬────────────┬────────────┬────────────┬──────────┐
 laptop      cka-cp1      cka-w1       cka-w2       cka-w3       router
 (ssh,       .201         .211         .212         .213         .1
  kubectl)    └────────────┴── macvtap on gmk:eno1 (.9) ┴────────────┘
                              plain QEMU/KVM processes
```

| Node    | FQDN                          | Role          | vCPU | RAM  | Disk |
|---------|-------------------------------|---------------|------|------|------|
| cka-cp1 | cka-cp1.cka-practice.local    | control plane | 4    | 8 GB | 40 G |
| cka-w1  | cka-w1.cka-practice.local     | worker        | 4    | 8 GB | 40 G |
| cka-w2  | cka-w2.cka-practice.local     | worker        | 4    | 8 GB | 40 G |
| cka-w3  | cka-w3.cka-practice.local     | worker        | 4    | 8 GB | 40 G |
| (alias) | k8s-api.cka-practice.local    | API endpoint → cka-cp1 | | | |

Disks are thin qcow2 overlays on one shared Ubuntu 26.04 cloud image.

## Host principle

gmk is **not reconfigured** — no packages, no bridge, no firewall/sysctl edits, RKE2 untouched.
See [01-host-gmk.md](01-host-gmk.md) for exactly what the lab does create (a directory and
temporary macvtap interfaces).

## Why it is built this way (mirrors the exam)

| Choice | Reason |
|---|---|
| **kubeadm** | CKA exam clusters are kubeadm-built: init/join/upgrade, etcd backup, static pods, kubelet troubleshooting. |
| **containerd** (systemd cgroup driver) | The exam's runtime; `crictl` is what you use on nodes. |
| **pkgs.k8s.io apt repo** | Official package source, as in the kubernetes.io docs you can use during the exam. |
| **Calico** CNI | Enforces NetworkPolicy (Flannel doesn't). |
| **1 control plane + 3 workers** | Enough for scheduling, taints/affinity, drain/cordon, worker upgrades. |
| **`controlPlaneEndpoint: k8s-api.cka-practice.local`** | A name, not an IP — certs stay valid if you later practise adding control-plane nodes. |
| **Install one minor version below the exam** | So "upgrade the cluster to vX.Y" is real practice. |
| **Cluster DNS domain stays `cluster.local`** | As in the exam. `cka-practice.local` is only for the VMs' host names. |

## Naming / addressing

- Hosts `cka-<role><n>`, FQDN `<name>.cka-practice.local`, resolved via `/etc/hosts` on every node
  (written by cloud-init). Nothing depends on your router's DNS.
- Pod CIDR `10.244.0.0/16`, Service CIDR `10.96.0.0/12` — must not overlap the LAN
  (Calico's default 192.168.0.0/16 would collide with 192.168.1.0/24, so we override it).

> **`.local` note:** `.local` is reserved for mDNS. It works because `/etc/hosts` is consulted first.
> On macOS a `.local` lookup can pause a few seconds before falling back to `/etc/hosts`; use short names if it bothers you.

## Secrets policy (repo is safe to push)

Never committed (gitignored and/or blocked by the pre-commit hook):
- `lab.env` (real IPs, key path, optional password hash) and `build/`
- kubeconfigs (`admin.conf`), `kubeadm join` tokens / CA hashes, certs, keys, etcd snapshots

Enable the hook once per clone: `git config core.hooksPath .githooks`
