#!/usr/bin/env bash
# CKA practice exam runner. Runs ON cka-cp1 as user cka (copy it there with exam/deploy-to-cp1.sh).
# Needs: kubectl working for cka, passwordless sudo, and `ssh cka-w1..3` from cka-cp1.
#
#   ~/cka-exam/exam.sh setup   <easy|medium|hard|all>   prepare the scenario(s) and start the clock
#   ~/cka-exam/exam.sh check   <easy|medium|hard|all>   grade (needs private/check.sh)
#   ~/cka-exam/exam.sh cleanup <easy|medium|hard|all>   remove everything the level created/broke
#   ~/cka-exam/exam.sh status
#
# Questions: questions-<level>.md. Take a VM snapshot first — hard/H1 upgrades the cluster.
set -uo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=exam/lib.sh
. "$DIR/lib.sh"
PRIV="$DIR/private"
HAVE_PRIV=0
if [ -f "$PRIV/sabotage.sh" ]; then
  # shellcheck disable=SC1091
  . "$PRIV/sabotage.sh"; HAVE_PRIV=1
fi

levels() {
  case "${1:-}" in
    easy|medium|hard) echo "$1" ;;
    all) echo "easy medium hard" ;;
    *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
  esac
}

require_cp1() {
  [ "$(hostname -s 2>/dev/null)" = "$CP" ] || [ "${EXAM_ANYWHERE:-0}" = 1 ] \
    || die "run this on $CP (exam/deploy-to-cp1.sh copies it there). Override: EXAM_ANYWHERE=1"
}

preflight() {
  kubectl get node "$CP" >/dev/null 2>&1 || die "kubectl can't reach the lab cluster (~/.kube/config?)"
  for n in $NODES; do on "$n" true || die "can't ssh to $n"; done
  on "$CP" 'sudo -n true' || die "cka user on $CP needs passwordless sudo"
}

# ---------------------------------------------------------------- EASY
setup_easy() {
  for x in e1 e2 e3 e4 e6 e7 e8; do mkns "exam-$x" easy; done
  on "$CP" 'mkdir -p ~/exam/e5'

  kubectl -n exam-e3 apply -f - >/dev/null <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: { name: e3-app, labels: { app: e3-app } }
spec:
  replicas: 2
  selector: { matchLabels: { app: e3-app } }
  template:
    metadata: { labels: { app: e3-app } }
    spec:
      containers:
        - { name: web, image: "nginx:1.27-alpine", ports: [ { containerPort: 80 } ] }
EOF

  kubectl -n exam-e8 apply -f - >/dev/null <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: e8-rollout
  annotations: { kubernetes.io/change-cause: "initial release nginx:1.27-alpine" }
spec:
  replicas: 2
  selector: { matchLabels: { app: e8-rollout } }
  template:
    metadata: { labels: { app: e8-rollout } }
    spec:
      containers:
        - { name: web, image: "nginx:1.27-alpine" }
EOF
  kubectl -n exam-e8 rollout status deploy/e8-rollout --timeout=180s >/dev/null
  kubectl -n exam-e8 set image deploy/e8-rollout web=nginx:1.27-alpinex >/dev/null
  kubectl -n exam-e8 annotate deploy/e8-rollout kubernetes.io/change-cause="hotfix release" --overwrite >/dev/null
}
cleanup_easy() {
  kubectl delete ns -l cka-exam=easy --wait=false >/dev/null 2>&1
  kubectl label node cka-w2 disk- >/dev/null 2>&1
  on "$CP" 'rm -rf ~/exam/e[0-9]*'
}

# ---------------------------------------------------------------- MEDIUM
setup_medium() {
  for x in m1 m2 m3 m4 m5 m7; do mkns "exam-$x" medium; done
  on "$CP" 'sudo mkdir -p /opt/exam/m6 && sudo chown cka: /opt/exam/m6'

  kubectl -n exam-m2 apply -f - >/dev/null <<'EOF'
apiVersion: v1
kind: Pod
metadata: { name: backend, labels: { role: backend } }
spec: { containers: [ { name: nginx, image: "nginx:1.27-alpine", ports: [ { containerPort: 80 } ] } ] }
---
apiVersion: v1
kind: Service
metadata: { name: backend }
spec: { selector: { role: backend }, ports: [ { port: 80, targetPort: 80 } ] }
---
apiVersion: v1
kind: Pod
metadata: { name: frontend, labels: { role: frontend } }
spec: { containers: [ { name: c, image: "busybox:1.36", command: [sleep, "86400"] } ] }
---
apiVersion: v1
kind: Pod
metadata: { name: other, labels: { role: other } }
spec: { containers: [ { name: c, image: "busybox:1.36", command: [sleep, "86400"] } ] }
EOF

  kubectl -n exam-m7 apply -f - >/dev/null <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: { name: m7-web }
spec:
  replicas: 2
  selector: { matchLabels: { app: m7-web } }
  template:
    metadata: { labels: { app: m7-web } }
    spec:
      containers:
        - name: web
          image: "nginx:1.27-alpine"
          resources: { requests: { cpu: 50m, memory: 32Mi }, limits: { cpu: 200m, memory: 64Mi } }
EOF

  if [ $HAVE_PRIV = 1 ]; then sabotage_medium; else warn "private/sabotage.sh missing — M8 not set up"; fi
}
cleanup_medium() {
  kubectl delete ns -l cka-exam=medium --wait=false >/dev/null 2>&1
  kubectl delete pv m3-pv --wait=false >/dev/null 2>&1
  kubectl taint node cka-w3 exam- >/dev/null 2>&1
  for w in $WORKERS; do on "$w" 'sudo rm -rf /srv/m3'; done
  on "$CP" 'sudo rm -rf /opt/exam/m6; rm -rf ~/exam/m[0-9]*'
}

# ---------------------------------------------------------------- HARD
setup_hard() {
  for x in h3 h4; do mkns "exam-$x" hard; done
  on "$CP" 'mkdir -p ~/exam/h5 ~/exam/h8/base'

  # H1 baseline versions
  kubectl get nodes -o jsonpath='{range .items[*]}{.metadata.name} {.status.nodeInfo.kubeletVersion}{"\n"}{end}' \
    > "$STATE_DIR/h1-baseline"

  # H4 Gateway API CRDs + backends (no controller needed — the task is about the API objects)
  if ! kubectl get crd gateways.gateway.networking.k8s.io >/dev/null 2>&1; then
    info "installing Gateway API CRDs"
    kubectl apply --server-side -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.4.0/standard-install.yaml >/dev/null
  fi
  kubectl apply -f - >/dev/null <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata: { name: exam-gc }
spec: { controllerName: example.com/exam-gateway-controller }
EOF
  for app in api web; do
    port=80; [ $app = api ] && port=8080
    kubectl -n exam-h4 create deployment "h4-$app" --image=nginx:1.27-alpine --dry-run=client -o yaml | kubectl apply -f - >/dev/null
    kubectl -n exam-h4 create service clusterip "$app" --tcp="$port:80" --dry-run=client -o yaml \
      | sed "s/app: $app/app: h4-$app/" | kubectl apply -f - >/dev/null
  done

  # H7 keep the original Corefile so cleanup can restore it
  [ -f "$STATE_DIR/Corefile.orig" ] || kubectl -n kube-system get cm coredns -o jsonpath='{.data.Corefile}' > "$STATE_DIR/Corefile.orig"

  # H8 kustomize base
  on "$CP" 'cat > ~/exam/h8/base/kustomization.yaml' <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - deployment.yaml
  - service.yaml
EOF
  on "$CP" 'cat > ~/exam/h8/base/deployment.yaml' <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: h8-app
  labels: { app: h8-app }
spec:
  replicas: 1
  selector: { matchLabels: { app: h8-app } }
  template:
    metadata: { labels: { app: h8-app } }
    spec:
      containers:
        - name: app
          image: "nginx:1.27-alpine"
          ports: [ { containerPort: 80 } ]
EOF
  on "$CP" 'cat > ~/exam/h8/base/service.yaml' <<'EOF'
apiVersion: v1
kind: Service
metadata: { name: h8-app }
spec:
  selector: { app: h8-app }
  ports: [ { port: 80, targetPort: 80 } ]
EOF

  if [ $HAVE_PRIV = 1 ]; then sabotage_hard; else warn "private/sabotage.sh missing — H2/H3 not set up"; fi
}
cleanup_hard() {
  [ $HAVE_PRIV = 1 ] && unsabotage_hard
  kubectl delete ns -l cka-exam=hard --wait=false >/dev/null 2>&1
  kubectl delete ns exam-h8-prod --wait=false >/dev/null 2>&1
  kubectl delete gatewayclass exam-gc >/dev/null 2>&1
  kubectl delete clusterrolebinding h5-viewer-binding >/dev/null 2>&1
  kubectl delete clusterrole h5-viewer >/dev/null 2>&1
  kubectl delete csr h5-dev >/dev/null 2>&1
  kubectl -n default delete pod h7-check --now >/dev/null 2>&1
  on cka-w1 'sudo sh -c "grep -l h6-static /etc/kubernetes/manifests/* 2>/dev/null | xargs -r rm -f"'
  if [ -f "$STATE_DIR/Corefile.orig" ]; then
    kubectl -n kube-system create cm coredns --from-file=Corefile="$STATE_DIR/Corefile.orig" --dry-run=client -o yaml \
      | kubectl replace -f - >/dev/null && rm -f "$STATE_DIR/Corefile.orig"
  fi
  on "$CP" 'rm -rf ~/exam/h[0-9]*'
  warn "H1 (cluster upgrade) can't be undone by cleanup — revert the VM snapshot if you want the old version back."
}

# ---------------------------------------------------------------- main
cmd="${1:-}"; lvl="${2:-}"
case "$cmd" in setup|check|cleanup|status) require_cp1 ;; esac
case "$cmd" in
  setup)
    preflight
    for l in $(levels "$lvl"); do
      info "setting up $l"; "setup_$l"
      date +%s > "$STATE_DIR/start-$l"
    done
    info "ready — clock started. Questions: $DIR/questions-<level>.md"
    ;;
  check)
    [ -f "$PRIV/check.sh" ] || die "private/check.sh not found (not in git — run exam/deploy-to-cp1.sh from the machine that has it)"
    # shellcheck disable=SC1091
    . "$PRIV/check.sh"
    for l in $(levels "$lvl"); do level_begin "$l"; "check_$l"; level_end; done
    total_end
    ;;
  cleanup)
    for l in $(levels "$lvl"); do info "cleaning up $l"; "cleanup_$l"; rm -f "$STATE_DIR/start-$l"; done
    info "done"
    ;;
  status)
    kubectl get ns -l cka-exam -L cka-exam 2>/dev/null || true
    for l in easy medium hard; do
      [ -f "$STATE_DIR/start-$l" ] && echo "$l: running for $(( ($(date +%s) - $(cat "$STATE_DIR/start-$l")) / 60 )) min"
    done; true
    ;;
  *) levels "" ;;
esac
