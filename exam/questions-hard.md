# CKA practice exam — HARD

**8 questions · 80 points · suggested time 90 min**

> ⚠️ Take a snapshot before setup: `./scripts/lab.sh stop all && ./scripts/lab.sh snapshot pre-exam-hard && ./scripts/lab.sh start all`
> (on gmk). H1 upgrades the cluster, and `cleanup` can't undo that.

Before starting: `exam/exam.sh setup hard`. Work on **`ssh cka-cp1`** as `cka`; some tasks need you on other nodes.
Questions are independent, but a cluster upgrade expects a healthy control plane — triage before you upgrade.
Grade with `exam/exam.sh check hard`.

---

### H1 · Cluster upgrade — 10 pts
Upgrade **`cka-cp1`** and **`cka-w1`** to the **next minor** Kubernetes version (latest patch of it),
e.g. v1.35.x → v1.36.y. Upgrade kubeadm, the control-plane components, kubelet and kubectl.
`cka-w2` and `cka-w3` stay on the current version. Both upgraded nodes must be `Ready` and schedulable afterwards.

---

### H2 · Node NotReady — 10 pts
Node **`cka-w2`** has become `NotReady`. Find out why and fix it **permanently**: the node must
come back `Ready` and stay `Ready` after a reboot of `cka-w2`.

---

### H3 · Pods stuck Pending — 10 pts
New pods in the cluster, e.g. `h3-probe` in namespace `exam-h3`, don't start.
Find the root cause in the control plane and fix it. `h3-probe` must end up `Running`.
Don't delete and recreate `h3-probe`.

---

### H4 · Gateway API — 10 pts
In namespace `exam-h4` there are Services `api` (port 8080) and `web` (port 80).
GatewayClass `exam-gc` exists.
1. Create a Gateway `h4-gw` using `exam-gc` with one listener named `http`, protocol `HTTP`, port `80`.
2. Create an HTTPRoute `h4-route` attached to `h4-gw`, for hostname `shop.cka-practice.local`:
   - path prefix `/api` → Service `api` port `8080`
   - path prefix `/` → Service `web` port `80`

(There is no controller for `exam-gc`, so the Gateway won't become *Programmed*. Only the objects are graded.)

---

### H5 · User with client certificate — 10 pts
On `cka-cp1`, in `/home/cka/exam/h5/`:
1. Create a private key `h5-dev.key` and a CSR for user **`h5-dev`**.
2. Get it signed by the cluster using a Kubernetes **CertificateSigningRequest** object named `h5-dev`
   (signer `kubernetes.io/kube-apiserver-client`), and approve it.
3. Create a kubeconfig `h5-dev.kubeconfig` for that user, with certs embedded, pointing at the lab cluster.
4. Create ClusterRole `h5-viewer` (get, list, watch on pods and deployments) and ClusterRoleBinding
   `h5-viewer-binding` for user `h5-dev`.

`kubectl --kubeconfig h5-dev.kubeconfig get pods -A` must work; `get secrets -A` must be forbidden.

---

### H6 · Static pod — 10 pts
Run a **static pod** named `h6-static` (image `nginx:1.27-alpine`) on node **`cka-w1`**.
It must show up in the API as a mirror pod in namespace `default`.

---

### H7 · CoreDNS — 10 pts
Make every pod in the cluster resolve `db.exam.internal` to **`10.10.10.10`**, by changing the
**CoreDNS configuration** (not `/etc/hosts`, not hostAliases). Normal cluster DNS
(`kubernetes.default.svc.cluster.local`) must keep working.

---

### H8 · Kustomize — 10 pts
On `cka-cp1` there is a Kustomize base in `/home/cka/exam/h8/base` (Deployment + Service `h8-app`).
Without modifying the base, create an overlay in `/home/cka/exam/h8/overlays/prod` that:
- deploys into namespace `exam-h8-prod` (create the namespace)
- prefixes all names with `prod-`
- sets the Deployment to **3** replicas
- adds label `env=prod` to all resources

Apply it with `kubectl apply -k`.
