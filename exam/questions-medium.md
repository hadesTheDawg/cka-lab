# CKA practice exam — MEDIUM

**8 questions · 56 points · suggested time 60 min**

Before starting: `exam/exam.sh setup medium`. Work on **`ssh cka-cp1`** as `cka` unless stated.
Grade with `exam/exam.sh check medium`.

---

### M1 · RBAC — 7 pts
In namespace `exam-m1`:
- ServiceAccount `m1-reader`
- Role `m1-pod-reader` allowing **get, list, watch** on **pods** only
- RoleBinding `m1-pod-reader-binding` giving the Role to the ServiceAccount

The ServiceAccount must **not** be able to delete pods, and must not be able to read pods in other namespaces.

---

### M2 · NetworkPolicy — 7 pts
Namespace `exam-m2` has pods `frontend` (`role=frontend`), `backend` (`role=backend`, nginx, Service `backend:80`)
and `other` (`role=other`).

Create a NetworkPolicy `m2-backend-allow` so that pods `role=backend` accept ingress **only** from pods
`role=frontend` on **TCP 80**. Everything else in the namespace must keep working as before.

---

### M3 · Static PV / PVC — 7 pts
1. Create a PersistentVolume `m3-pv`: `1Gi`, `ReadWriteOnce`, reclaim policy **Retain**,
   storageClassName `manual`, hostPath `/srv/m3` (create the directory if missing).
2. In namespace `exam-m3` create a PVC `m3-pvc` requesting `500Mi` from storageClassName `manual`.
   It must bind to `m3-pv`.
3. Create a Pod `m3-pod` (image `busybox:1.36`) that mounts the claim at `/data` and writes
   `hello` into `/data/hello.txt`, then keeps running.

---

### M4 · Native sidecar — 7 pts
In namespace `exam-m4` create a Pod `m4-logger`:
- Container `app` (`busybox:1.36`) appends the current date to `/var/log/app/app.log` every 5 seconds.
- A **native sidecar** named `log-tail` (`busybox:1.36`) runs `tail -F /var/log/app/app.log`.
  (Native sidecar = an init container that keeps running for the lifetime of the Pod.)
- Both share the log directory through an `emptyDir` volume.

`kubectl logs m4-logger -c log-tail` must show the dates.

---

### M5 · Taints, tolerations, affinity — 7 pts
1. Taint node `cka-w3` with `exam=hard:NoSchedule`.
2. In namespace `exam-m5` create a Deployment `m5-tolerant` (`nginx:1.27-alpine`, 2 replicas) whose
   pods run **only** on `cka-w3`, using a toleration and a **required** node affinity (not `nodeName`, not `nodeSelector`).

---

### M6 · etcd backup — 7 pts
On `cka-cp1`:
1. Take a snapshot of the running etcd and save it as `/opt/exam/m6/etcd.db`.
2. Write the etcd **data directory** currently used by the etcd static pod into
   `/opt/exam/m6/data-dir.txt` (path only).

Use the certificates the etcd pod already uses. `etcdctl` may not be installed on the node —
getting a working `etcdctl` is part of the task.

---

### M7 · HorizontalPodAutoscaler — 7 pts
In namespace `exam-m7` create an HPA `m7-hpa` (autoscaling/v2) for Deployment `m7-web`:
min **2**, max **6**, target **60 %** average CPU utilisation.

---

### M8 · Service troubleshooting — 7 pts
In namespace `exam-m8`, pod `m8-client` can't reach the application behind Service `m8-shop`
(`wget -qO- http://m8-shop` from the client fails).

Fix it **without changing the Deployment**. The Service must keep port `80`.
