#!/usr/bin/env bash
# Plain-QEMU manager for the CKA practice VMs on gmk.
#
# Touches ONLY:
#   - $LAB_DIR (base image, disks, seed ISOs, runtime sockets)
#   - one macvtap interface per running VM (mvt-<node>) on $HOST_NIC, created at start, deleted at stop
# Never touches: NetworkManager connections, firewalld, sysctls, packages, RKE2, Docker, libvirt.
#
# Usage: scripts/lab.sh <command> [node|all]
#   prepare               download+verify base image, render cloud-init, build seed ISOs, create disks
#   start   [node|all]    create macvtap + boot VM(s)
#   stop    [node|all]    ACPI shutdown (hard quit after timeout), remove macvtap
#   status                show VMs
#   console <node>        serial console (Ctrl-] to leave)
#   cmd     <node>        print the full qemu command line (to learn what is going on)
#   snapshot <name> [node|all]   internal qcow2 snapshot (VMs must be stopped)
#   revert   <name> [node|all]   revert to snapshot (VMs must be stopped)
#   snapshots [node|all]         list snapshots
#   rmsnap   <name> [node|all]   delete snapshot
#   destroy <node|all>    stop and DELETE disk(s) (base image is kept)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="${ROOT}/lab.env"
[[ -f "$ENV_FILE" ]] || { echo "Missing $ENV_FILE — cp lab.env.example lab.env and edit it." >&2; exit 1; }
# shellcheck disable=SC1090
source "$ENV_FILE"
: "${LAB_DIR:?}" "${HOST_NIC:?}" "${NODES:?}"

BASE_DIR="$LAB_DIR/base"; DISKS="$LAB_DIR/disks"; SEEDS="$LAB_DIR/seeds"; RUN="$LAB_DIR/run"
BASE_IMG="$BASE_DIR/$(basename "$UBUNTU_IMAGE_URL")"
STOP_TIMEOUT="${STOP_TIMEOUT:-120}"

die()  { echo "error: $*" >&2; exit 1; }
need_root() { [[ $EUID -eq 0 ]] || die "run as root (macvtap needs CAP_NET_ADMIN)"; }
node_line() { awk -v n="$1" '$1==n' <<<"$NODES"; }
all_nodes() { awk 'NF{print $1}' <<<"$NODES"; }
targets() {
  local t="${1:-all}"
  if [[ "$t" == all ]]; then all_nodes; else [[ -n "$(node_line "$t")" ]] || die "unknown node: $t"; echo "$t"; fi
}
tapname()   { echo "mvt-$1" | cut -c1-15; }
pid_of()    { [[ -f "$RUN/$1.pid" ]] && cat "$RUN/$1.pid"; }
is_running(){ local p; p="$(pid_of "$1" 2>/dev/null)" && [[ -n "$p" ]] && kill -0 "$p" 2>/dev/null; }
mon()       { echo "$2" | socat - "UNIX-CONNECT:$RUN/$1.monitor" >/dev/null 2>&1 || true; }

build_cmd() {
  local name ip mac vcpu ram disk
  read -r name ip mac vcpu ram disk <<<"$(node_line "$1")"
  QEMU_CMD=(qemu-system-x86_64
    -name "$name,process=qemu-$name"
    -machine q35,accel=kvm -cpu host -smp "$vcpu" -m "$ram"
    -drive "file=$DISKS/$name.qcow2,if=virtio,format=qcow2,discard=unmap"
    -drive "file=$SEEDS/$name-seed.iso,media=cdrom,readonly=on"
    -netdev tap,id=net0,vhost=on,fd=3
    -device "virtio-net-pci,netdev=net0,mac=$mac"
    -device virtio-rng-pci
    -device virtio-serial
    -chardev "socket,id=qga0,path=$RUN/$name.qga,server=on,wait=off"
    -device virtserialport,chardev=qga0,name=org.qemu.guest_agent.0
    -serial "unix:$RUN/$name.console,server=on,wait=off"
    -monitor "unix:$RUN/$name.monitor,server=on,wait=off"
    -display none -daemonize -pidfile "$RUN/$name.pid")
}

cmd_prepare() {
  need_root
  mkdir -p "$BASE_DIR" "$DISKS" "$SEEDS" "$RUN"
  # btrfs: disable copy-on-write for VM images (only effective while dirs are empty; harmless elsewhere)
  chattr +C "$BASE_DIR" "$DISKS" 2>/dev/null || true

  if [[ ! -f "$BASE_IMG" ]]; then
    echo ">> downloading $(basename "$BASE_IMG")"
    curl -fL --progress-bar -o "$BASE_IMG.part" "$UBUNTU_IMAGE_URL"
    curl -fsSL -o "$BASE_DIR/SHA256SUMS" "$(dirname "$UBUNTU_IMAGE_URL")/SHA256SUMS"
    want="$(awk -v f="$(basename "$BASE_IMG")" '$2==f || $2=="*"f {print $1}' "$BASE_DIR/SHA256SUMS")"
    have="$(sha256sum "$BASE_IMG.part" | awk '{print $1}')"
    [[ -n "$want" && "$want" == "$have" ]] || die "checksum mismatch for base image"
    mv "$BASE_IMG.part" "$BASE_IMG"
    echo ">> checksum OK"
  fi

  "$ROOT/scripts/render-cloud-init.sh"
  for n in $(all_nodes); do
    mkisofs -quiet -output "$SEEDS/$n-seed.iso" -volid cidata -joliet -rock \
      "$ROOT/build/$n/user-data" "$ROOT/build/$n/meta-data" "$ROOT/build/$n/network-config"
    if [[ ! -f "$DISKS/$n.qcow2" ]]; then
      read -r _ _ _ _ _ disk <<<"$(node_line "$n")"
      qemu-img create -q -f qcow2 -F qcow2 -b "$BASE_IMG" "$DISKS/$n.qcow2" "${disk}G"
      echo ">> disk $DISKS/$n.qcow2 (${disk}G, backed by base image)"
    else
      echo ">> disk $DISKS/$n.qcow2 exists, left as is"
    fi
  done
  echo ">> prepared. Next: scripts/lab.sh start all"
}

start_one() {
  local name="$1" ip mac tap idx
  if is_running "$name"; then echo "$name already running"; return; fi
  [[ -f "$DISKS/$name.qcow2" ]] || die "no disk for $name — run: scripts/lab.sh prepare"
  read -r _ ip mac _ <<<"$(node_line "$name")"
  tap="$(tapname "$name")"
  ip link show "$tap" &>/dev/null || ip link add link "$HOST_NIC" name "$tap" type macvtap mode bridge
  ip link set "$tap" address "$mac" up
  idx="$(cat "/sys/class/net/$tap/ifindex")"
  build_cmd "$name"
  "${QEMU_CMD[@]}" 3<>"/dev/tap$idx"
  echo "$name started (pid $(pid_of "$name"), ip $ip, if $tap)"
}

stop_one() {
  local name="$1" i
  if is_running "$name"; then
    echo -n "$name: ACPI powerdown"
    mon "$name" system_powerdown
    for ((i=0; i<STOP_TIMEOUT; i+=2)); do is_running "$name" || break; echo -n .; sleep 2; done
    if is_running "$name"; then echo -n " timeout, quitting"; mon "$name" quit; sleep 2; fi
    echo
  fi
  ip link del "$(tapname "$name")" 2>/dev/null || true
  rm -f "$RUN/$name".{pid,monitor,console,qga}
}

require_stopped() { for n in "$@"; do ! is_running "$n" || die "$n is running — scripts/lab.sh stop $n"; done; }

cmd_status() {
  printf '%-10s %-8s %-8s %-16s %s\n' NODE STATE PID IP MACVTAP
  for n in $(all_nodes); do
    read -r _ ip _ <<<"$(node_line "$n")"
    if is_running "$n"; then st=running; p="$(pid_of "$n")"; else st=stopped; p=-; fi
    t="$(tapname "$n")"; ip link show "$t" &>/dev/null || t=-
    printf '%-10s %-8s %-8s %-16s %s\n' "$n" "$st" "$p" "$ip" "$t"
  done
}

c="${1:-}"; shift || true
case "$c" in
  prepare)   cmd_prepare ;;
  start)     need_root; mkdir -p "$RUN"; for n in $(targets "${1:-all}"); do start_one "$n"; done ;;
  stop)      need_root; for n in $(targets "${1:-all}"); do stop_one "$n"; done ;;
  status)    cmd_status ;;
  console)   [[ -n "${1:-}" ]] || die "usage: console <node>"; is_running "$1" || die "$1 not running"
             echo "Connected to $1 serial console. Press Ctrl-] to leave. (Hit Enter for a prompt.)"
             exec socat -,raw,echo=0,escape=0x1d "UNIX-CONNECT:$RUN/$1.console" ;;
  cmd)       [[ -n "${1:-}" ]] || die "usage: cmd <node>"; build_cmd "$(targets "$1")"
             printf '%q ' "${QEMU_CMD[@]}"; echo '3<>/dev/tap<ifindex of mvt-'"$1"'>' ;;
  snapshot|revert|rmsnap)
             [[ -n "${1:-}" ]] || die "usage: $c <snapshot-name> [node|all]"; s="$1"; shift
             mapfile -t ns < <(targets "${1:-all}"); require_stopped "${ns[@]}"
             flag=$([[ $c == snapshot ]] && echo -c || ([[ $c == revert ]] && echo -a || echo -d))
             for n in "${ns[@]}"; do qemu-img snapshot "$flag" "$s" "$DISKS/$n.qcow2"; echo "$c $s: $n"; done ;;
  snapshots) for n in $(targets "${1:-all}"); do echo "== $n"; qemu-img snapshot -l -U "$DISKS/$n.qcow2" | tail -n +3; done ;;
  destroy)   need_root; [[ -n "${1:-}" ]] || die "usage: destroy <node|all>"
             read -r -p "Type 'destroy' to delete disk(s) for: $(targets "$1" | xargs): " ok; [[ $ok == destroy ]] || exit 1
             for n in $(targets "$1"); do stop_one "$n"; rm -f "$DISKS/$n.qcow2" "$SEEDS/$n-seed.iso"; echo "destroyed $n"; done ;;
  *)         sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
