# CKA practice exam — EASY

**8 questions · 32 points · suggested time 35 min**

Before starting: `exam/exam.sh setup easy` (from your laptop). Work on **`ssh cka-cp1`** as user `cka`
unless a question says otherwise. Allowed: kubernetes.io/docs and `kubectl explain`.
Grade with `exam/exam.sh check easy`.

---

### E1 · Pod — 4 pts
In namespace `exam-e1` create a Pod named `e1-web` using image `nginx:1.27-alpine`.
- The Pod must have the label `tier=web`
- It must declare container port `80`

---

### E2 · Deployment — 4 pts
In namespace `exam-e2` create a Deployment `e2-api`:
- image `httpd:2.4-alpine`, **3** replicas
- the container must be named `api`
- pods labelled `app=e2-api`

---

### E3 · Service — 4 pts
Deployment `e3-app` already exists in namespace `exam-e3`.
Expose it with a Service named `e3-svc` of type **NodePort**: port `80` → container port `80`,
fixed nodePort **`30080`**. Verify you can reach it via `http://cka-w1:30080`.

---

### E4 · ConfigMap as environment — 4 pts
In namespace `exam-e4`:
1. Create a ConfigMap `e4-config` with `APP_MODE=exam` and `APP_LEVEL=easy`.
2. Create a Pod `e4-pod` (image `busybox:1.36`, command `sleep 3600`) that loads **all** keys of
   `e4-config` as environment variables.

---

### E5 · Cluster info — 4 pts
Write the exact container **image** (including tag) used by the etcd static pod on `cka-cp1`
into the file `/home/cka/exam/e5/etcd-image.txt` on `cka-cp1` (single line, image only).

---

### E6 · Node labels & nodeSelector — 4 pts
1. Label node `cka-w2` with `disk=ssd`.
2. In namespace `exam-e6` create a Pod `e6-ssd` (image `nginx:1.27-alpine`) that can **only** be
   scheduled on nodes with `disk=ssd`.

---

### E7 · ServiceAccount — 4 pts
In namespace `exam-e7`:
1. Create a ServiceAccount `e7-sa`.
2. Create a Pod `e7-pod` (image `nginx:1.27-alpine`) that runs as `e7-sa` and does **not**
   automount the service account token.

---

### E8 · Rollback — 4 pts
Someone pushed a broken release of Deployment `e8-rollout` in namespace `exam-e8`.
Roll it back to the last working revision. All replicas must be available afterwards.
