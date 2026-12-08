# shellcheck shell=bash
# Shared helpers for the CKA practice exam. Public: contains no answers.
# Compatible with bash 3.2 (macOS) — no mapfile, no associative arrays.

CP="cka-cp1"
WORKERS="cka-w1 cka-w2 cka-w3"
NODES="$CP $WORKERS"
STATE_DIR="${CKA_EXAM_STATE:-$HOME/.cka-exam}"
mkdir -p "$STATE_DIR"

if [ -t 1 ]; then BOLD=$'\033[1m'; GREEN=$'\033[32m'; RED=$'\033[31m'; YELLOW=$'\033[33m'; RESET=$'\033[0m'
else BOLD=""; GREEN=""; RED=""; YELLOW=""; RESET=""; fi

die()  { echo "${RED}error:${RESET} $*" >&2; exit 1; }
info() { echo "${BOLD}>>${RESET} $*"; }
warn() { echo "${YELLOW}!!${RESET} $*"; }

# Run a shell snippet on a node (locally if this machine IS that node). stdin is passed through.
on() {
  local node="$1"; shift
  if [ "$(hostname -s 2>/dev/null)" = "$node" ]; then bash -c "$*"
  else ssh -o BatchMode=yes -o ConnectTimeout=8 "$node" "$*"; fi
}

# Create a namespace labelled with its exam level (cleanup deletes by label).
mkns() {
  kubectl get ns "$1" >/dev/null 2>&1 || kubectl create ns "$1" >/dev/null
  kubectl label ns "$1" cka-exam="$2" --overwrite >/dev/null
}

# jsonpath getter: jp <kubectl get args...> <jsonpath-without-braces>
jp() {
  local path="${*: -1}" n=$(($# - 1))
  kubectl get "${@:1:$n}" -o "jsonpath={$path}" 2>/dev/null
}

# ---------- scoring ----------
Q_ID=""; Q_SCORE=0; Q_MAX=0; L_SCORE=0; L_MAX=0; T_SCORE=0; T_MAX=0; L_NAME=""

q() {   # q <id> <title>
  q_end
  Q_ID="$1"; Q_SCORE=0; Q_MAX=0
  printf '\n%s%s%s  %s\n' "$BOLD" "$1" "$RESET" "$2"
}
q_end() {
  [ -n "$Q_ID" ] || return 0
  printf '   %s→ %s: %d/%d%s\n' "$BOLD" "$Q_ID" "$Q_SCORE" "$Q_MAX" "$RESET"
  L_SCORE=$((L_SCORE + Q_SCORE)); L_MAX=$((L_MAX + Q_MAX)); Q_ID=""
}
# chk <points> <description> <shell expression that must succeed>
chk() {
  local pts="$1" desc="$2" cmd="$3"
  Q_MAX=$((Q_MAX + pts))
  if ( eval "$cmd" ) >/dev/null 2>&1; then
    Q_SCORE=$((Q_SCORE + pts)); printf '   %s✔%s %-62s +%d\n' "$GREEN" "$RESET" "$desc" "$pts"
  else
    printf '   %s✘%s %-62s 0/%d\n' "$RED" "$RESET" "$desc" "$pts"
  fi
}
level_begin() { L_NAME="$1"; L_SCORE=0; L_MAX=0; printf '\n%s========== %s ==========%s\n' "$BOLD" "$(echo "$1" | tr a-z A-Z)" "$RESET"; }
level_end() {
  q_end
  local pct=0; [ "$L_MAX" -gt 0 ] && pct=$((L_SCORE * 100 / L_MAX))
  printf '\n%s%s: %d/%d (%d%%)%s' "$BOLD" "$L_NAME" "$L_SCORE" "$L_MAX" "$pct" "$RESET"
  if [ -f "$STATE_DIR/start-$L_NAME" ]; then
    local s; s=$(cat "$STATE_DIR/start-$L_NAME"); printf '   elapsed: %d min' $(( ($(date +%s) - s) / 60 ))
  fi
  echo
  T_SCORE=$((T_SCORE + L_SCORE)); T_MAX=$((T_MAX + L_MAX))
}
total_end() {
  local pct=0; [ "$T_MAX" -gt 0 ] && pct=$((T_SCORE * 100 / T_MAX))
  local verdict="${RED}below pass mark${RESET}"; [ "$pct" -ge 66 ] && verdict="${GREEN}PASS (≥66%)${RESET}"
  printf '\n%sTOTAL: %d/%d (%d%%)%s  %s\n' "$BOLD" "$T_SCORE" "$T_MAX" "$pct" "$RESET" "$verdict"
}
