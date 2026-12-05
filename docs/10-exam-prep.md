# 10 — CKA exam prep

> Verify current details on the official pages before booking — they change:
> - Exam page & handbook: <https://training.linuxfoundation.org/certification/certified-kubernetes-administrator-cka/>
> - Curriculum (domains/weights + current Kubernetes version): <https://github.com/cncf/curriculum>

## Exam format (as of the last curriculum revision — re-check)

- 2 hours, performance-based, ~15–20 tasks, remote proctored (PSI secure browser, remote Linux desktop).
- Passing score 66 %. One free retake. Two **killer.sh** simulator sessions come with the registration — use one mid-prep, one in the last week.
- Allowed during the exam: kubernetes.io/docs, kubernetes.io/blog, and a few other project docs listed in the handbook (e.g. Helm, Gateway API). **Practise finding things there** — don't bookmark-hunt in the exam.
- Every task starts with a `kubectl config use-context …` or `ssh <node>` line. **Always run it.**

## Domains & weights

| Domain | Weight | Practise in this lab |
|---|---|---|
| **Troubleshooting** | 30 % | broken kubelet, bad static-pod manifest, NotReady nodes, failing Services/DNS, logs & events, `kubectl top` |
| **Cluster Architecture, Installation & Configuration** | 25 % | kubeadm init/join/**upgrade**, etcd backup/restore, RBAC, Helm & Kustomize, CRDs/operators, CNI/CSI/CRI, HA control-plane concepts |
| **Services & Networking** | 20 % | Service types, NetworkPolicy, **Gateway API**, Ingress, CoreDNS |
| **Workloads & Scheduling** | 15 % | Deployments/rollouts/rollbacks, ConfigMaps/Secrets, HPA, requests/limits, affinity/taints/tolerations, PriorityClass |
| **Storage** | 10 % | StorageClass, PV/PVC, access modes, reclaim policies, dynamic provisioning |

## Study plan (Dec 2026 → exam in Jan 2027, ~8 weeks, ~1 h/day)

| Week | Dates | Focus | Lab milestone |
|---|---|---|---|
| 1 | Dec 7–13 | Build the lab ([02](02-create-vms.md)–[07](07-verify.md)). Do it **twice** (revert to `10-k8s-prereqs`). | `20-cluster-ready` |
| 2 | Dec 14–20 | Cluster architecture: static pods, certs, kubeconfig, RBAC, etcd backup/restore | `30-addons` |
| 3 | Dec 21–27 | Workloads & scheduling, Helm, Kustomize | |
| 4 | Dec 28–Jan 3 | Services & Networking: Services, NetworkPolicy, Gateway API, Ingress, CoreDNS | |
| 5 | Jan 4–10 | Storage + **cluster upgrade** (to the exam version) | |
| 6 | Jan 11–17 | Troubleshooting week — break things on purpose (drills T*) | **killer.sh #1** |
| 7 | Jan 18–24 | Re-do weak areas, speed drills against the clock | |
| 8 | Jan 25–31 | Light review, **killer.sh #2**, exam | 🎯 |

Book the exam slot early — January slots before deadlines fill up.

## Speed habits

```bash
alias k=kubectl; export do="--dry-run=client -o yaml"
k create deploy x --image=nginx $do > x.yaml          # generate, don't handwrite
k explain pod.spec.containers.livenessProbe --recursive | less
k get pod x -o yaml | less ; k describe ; k get events --sort-by=.lastTimestamp
journalctl -u kubelet -e ; crictl ps -a ; crictl logs <id>
```

## Drills (no answers here — solve with kubernetes.io/docs only; time yourself)

Revert to `20-cluster-ready` / `30-addons` between drills as needed. Track in [PROGRESS.md](../PROGRESS.md).

### Cluster architecture & installation
- [ ] A1 Take an etcd snapshot to `/opt/backup/etcd.db` using the certs from the etcd static pod manifest, then restore it into a new data dir and point etcd at it.
- [ ] A2 Upgrade the control plane, then one worker, to the next minor version (drain → upgrade kubeadm → `kubeadm upgrade` → kubelet/kubectl → uncordon).
- [ ] A3 Create user `jane` with a client certificate (CSR API), a kubeconfig, and a Role allowing get/list pods in namespace `dev` only. Verify with `kubectl auth can-i --as jane`.
- [ ] A4 ServiceAccount `deployer` in `ci` that can create Deployments cluster-wide (ClusterRole + RoleBinding vs ClusterRoleBinding — know the difference).
- [ ] A5 Check and renew all control-plane certificates with kubeadm.
- [ ] A6 Install an app with Helm into its own namespace with a custom value; upgrade it; roll it back.
- [ ] A7 Use Kustomize to deploy the same app to `dev` and `prod` with different replicas and labels.
- [ ] A8 Install a CRD + a small operator (e.g. cert-manager via Helm) and list its custom resources.
- [ ] A9 Revert to `10-k8s-prereqs` and build the cluster again using **only `kubeadm init` flags** (no config file), with Flannel this time. Time it.

### Workloads & scheduling
- [ ] W1 Deployment with 4 replicas, rolling update to a new image with maxSurge 1 / maxUnavailable 0, then roll back.
- [ ] W2 Pod consuming a ConfigMap as env and a Secret as a mounted file.
- [ ] W3 HPA on a Deployment, 50 % CPU, 1–5 replicas; generate load and watch it scale.
- [ ] W4 Taint `cka-w3` so only pods with a matching toleration run there; schedule one with nodeAffinity to it.
- [ ] W5 PriorityClass + a pod that preempts lower-priority pods on a full node.
- [ ] W6 Sidecar (native, `restartPolicy: Always` initContainer) that tails a log file written by the main container.
- [ ] W7 Namespace with a ResourceQuota and LimitRange; show a pod rejected by it.

### Services & networking
- [ ] N1 Expose a Deployment as ClusterIP, NodePort; test both; inspect EndpointSlices.
- [ ] N2 NetworkPolicy: in namespace `app`, only pods labelled `role=frontend` may reach `role=db` on 5432; also allow DNS egress.
- [ ] N3 Gateway + HTTPRoute routing `/api` and `/web` to two Services; then a header-based route.
- [ ] N4 Ingress resource with two hosts and path rules.
- [ ] N5 Change CoreDNS so `*.lab.internal` forwards to a specific resolver; verify from a pod.

### Storage
- [ ] S1 Static hostPath PV (Retain) + PVC that binds to it; delete the PVC and explain the PV state.
- [ ] S2 PVC on the `local-path` StorageClass; pod writes data; delete/recreate the pod and show the data survives.
- [ ] S3 StorageClass with `WaitForFirstConsumer` and `allowVolumeExpansion`; explain when binding happens.

### Troubleshooting (have a friend — or Claude — break it, or break it yourself and wait a day)
- [ ] T1 `systemctl stop kubelet` on a worker → find & fix why it's NotReady.
- [ ] T2 Typo in `/etc/kubernetes/manifests/kube-apiserver.yaml` (bad flag / wrong cert path) → recover with `crictl` + logs.
- [ ] T3 kube-scheduler manifest broken → pods Pending → fix.
- [ ] T4 Service selector doesn't match pod labels → no endpoints → fix.
- [ ] T5 CoreDNS scaled to 0 / bad Corefile → DNS failures → fix.
- [ ] T6 Wrong containerd cgroup driver / containerd stopped on a node → fix.
- [ ] T7 Pod CrashLoopBackOff from a bad command; OOMKilled pod from a tight limit → diagnose both from `describe`/logs.
- [ ] T8 Expired/wrong kubeconfig context → regain admin access from `/etc/kubernetes/admin.conf`.
- [ ] T9 Find the pod using the most CPU across all namespaces and write its name to a file.

## Keeping notes in this repo

Put your own notes/YAML in `notes/` (create it). **Never** commit kubeconfigs, certs, keys,
join tokens or Secret values with real data — the pre-commit hook will try to stop you.
