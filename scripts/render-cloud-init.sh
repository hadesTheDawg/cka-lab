#!/usr/bin/env bash
# Renders cloud-init NoCloud files for every node in lab.env into build/<node>/.
# Called by `scripts/lab.sh prepare`, which packs them into seed ISOs. Safe to run on its own to inspect.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="${ROOT}/lab.env"
[[ -f "$ENV_FILE" ]] || { echo "Missing $ENV_FILE — cp lab.env.example lab.env and edit it." >&2; exit 1; }
# shellcheck disable=SC1090
source "$ENV_FILE"

PUBKEY_FILE="${SSH_PUBKEY_FILE/#\~/$HOME}"
[[ -f "$PUBKEY_FILE" ]] || { echo "SSH public key not found: $PUBKEY_FILE" >&2; exit 1; }
PUBKEY="$(cat "$PUBKEY_FILE")"
[[ "$PUBKEY" == ssh-* || "$PUBKEY" == ecdsa-* ]] || { echo "$PUBKEY_FILE does not look like a PUBLIC key" >&2; exit 1; }

OUT="${ROOT}/build"
mkdir -p "$OUT"

# ---- shared /etc/hosts for all nodes ----
first_ip=""
{
  echo "127.0.0.1 localhost"
  echo "::1 localhost ip6-localhost ip6-loopback"
  echo
  echo "# CKA lab nodes"
  while read -r name ip _; do
    [[ -z "${name:-}" ]] && continue
    [[ -z "$first_ip" ]] && first_ip="$ip"
    printf '%-15s %s.%s %s\n' "$ip" "$name" "$DOMAIN" "$name"
  done <<< "$NODES"
  printf '%-15s %s.%s %s\n' "$first_ip" "$API_ALIAS" "$DOMAIN" "$API_ALIAS"
} > "$OUT/hosts"

while read -r name ip mac vcpu ram disk; do
  [[ -z "${name:-}" ]] && continue
  d="$OUT/$name"; mkdir -p "$d"

  cat > "$d/meta-data" <<EOF
instance-id: iid-${name}
local-hostname: ${name}
EOF

  cat > "$d/network-config" <<EOF
version: 2
ethernets:
  lan:
    match:
      macaddress: "${mac}"
    dhcp4: false
    dhcp6: false
    addresses: [${ip}/${LAN_PREFIX}]
    routes:
      - to: default
        via: ${LAN_GATEWAY}
    nameservers:
      addresses: [${LAN_DNS}]
      search: [${DOMAIN}]
EOF

  if [[ -n "${CONSOLE_PASSWORD_HASH:-}" ]]; then
    pw_lines="    lock_passwd: false
    passwd: \"${CONSOLE_PASSWORD_HASH}\""
  else
    pw_lines="    lock_passwd: true"
  fi

  cat > "$d/user-data" <<EOF
#cloud-config
hostname: ${name}
fqdn: ${name}.${DOMAIN}
manage_etc_hosts: false
timezone: ${TIMEZONE}
users:
  - name: ${VM_USER}
    groups: [sudo]
    shell: /bin/bash
    sudo: "ALL=(ALL) NOPASSWD:ALL"
${pw_lines}
    ssh_authorized_keys:
      - ${PUBKEY}
ssh_pwauth: false
disable_root: true
package_update: true
packages:
  - qemu-guest-agent
  - vim
  - bash-completion
write_files:
  - path: /etc/hosts
    permissions: "0644"
    content: |
$(sed 's/^/      /' "$OUT/hosts")
runcmd:
  - [systemctl, enable, --now, qemu-guest-agent]
EOF

  echo "rendered $d  (ip=$ip mac=$mac vcpu=$vcpu ram=${ram}MB disk=${disk}G)"
done <<< "$NODES"

echo "build/ is gitignored."
