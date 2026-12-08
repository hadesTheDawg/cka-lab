<img src="assets/icon.svg" width="64" height="64" alt="">

# CKA practice lab

A hands-on, from-scratch Kubernetes lab for the **Certified Kubernetes Administrator** exam (target: January 2027).

- 4 × **Ubuntu 26.04** VMs (1 control plane + 3 workers) as **plain QEMU/KVM** processes on the host `gmk`
- **Bridged onto the LAN** (macvtap on `eno1`) — every VM has its own LAN IP, reachable from your laptop
- Built the exam way: **kubeadm + containerd + pkgs.k8s.io + Calico**
- Names under **`cka-practice.local`**
- **gmk is not reconfigured** — no packages, bridges, firewall or RKE2 changes ([details](docs/01-host-gmk.md))
- Only the VM plumbing is scripted. **You install Kubernetes by hand**, step by step.

| Node | IP | FQDN |
|---|---|---|
| cka-cp1 | 192.168.1.201 | cka-cp1.cka-practice.local (+ `k8s-api.cka-practice.local`) |
| cka-w1 | 192.168.1.211 | cka-w1.cka-practice.local |
| cka-w2 | 192.168.1.212 | cka-w2.cka-practice.local |
| cka-w3 | 192.168.1.213 | cka-w3.cka-practice.local |

## Path

| # | Guide | Where |
|---|---|---|
| 00 | [Architecture & design decisions](docs/00-architecture.md) | read |
| 01 | [Host gmk — read-only checks, clone repo, `lab.env`](docs/01-host-gmk.md) | gmk |
| 02 | [Create the VMs (QEMU, cloud-init, macvtap)](docs/02-create-vms.md) | gmk |
| 03 | [Node prep: containerd, kubeadm/kubelet/kubectl](docs/03-node-prep.md) | all nodes |
| 04 | [`kubeadm init` the control plane](docs/04-control-plane.md) | cka-cp1 |
| 05 | [CNI: Calico](docs/05-cni-calico.md) | cka-cp1 |
| 06 | [Join workers](docs/06-join-workers.md) | workers |
| 07 | [Verify](docs/07-verify.md) | cka-cp1 / laptop |
| 08 | [Snapshots & reset](docs/08-snapshots-and-reset.md) | gmk |
| 09 | [Add-ons: Helm, metrics-server, storage, Gateway API](docs/09-addons.md) | cka-cp1 |
| 10 | [**Exam prep: plan, domains, drills**](docs/10-exam-prep.md) | — |
| 11 | [**Practice exam: easy / medium / hard, auto-graded**](exam/README.md) | cka-cp1 |

Track progress in [PROGRESS.md](PROGRESS.md).

## Quick start (on gmk, as root)

```bash
git clone <this-repo> /root/cka && cd /root/cka
git config core.hooksPath .githooks          # secret guard
cp lab.env.example lab.env && vi lab.env     # gitignored
./scripts/lab.sh prepare
./scripts/lab.sh start all
./scripts/lab.sh status
```

`scripts/lab.sh`: `prepare | start | stop | status | console | cmd | snapshot | revert | snapshots | rmsnap | destroy`

## No secrets in git

`lab.env`, `build/`, kubeconfigs, certs/keys, join tokens and etcd snapshots are gitignored, and
`.githooks/pre-commit` blocks commits that look like keys, tokens, kubeconfig credentials or password hashes.
