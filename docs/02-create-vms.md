# 02 — Create the 4 Ubuntu 26.04 VMs (plain QEMU)

Run on **gmk as root**, from the repo directory. `scripts/lab.sh` wraps the boring parts; this
page explains what each step does so you're never running a black box.

```bash
ssh root@gmk
cd /root/cka
./scripts/lab.sh          # prints help
```

## 1. Prepare: base image, cloud-init seeds, disks

```bash
./scripts/lab.sh prepare
```

What it does:
1. Creates `/var/lib/cka-lab/{base,disks,seeds,run}` (btrfs copy-on-write disabled on the image dirs).
2. Downloads the **Ubuntu 26.04 cloud image** and verifies it against Ubuntu's `SHA256SUMS`.
3. Runs `scripts/render-cloud-init.sh` → `build/<node>/{user-data,meta-data,network-config}`.
4. Packs each into a NoCloud seed ISO (volume label `cidata`) with `mkisofs`.
5. Creates a 40 GB **qcow2 overlay** per node, backed by the read-only base image:
   `qemu-img create -f qcow2 -F qcow2 -b <base.img> <node>.qcow2 40G`

Read what each VM will get at first boot:
```bash
cat build/cka-cp1/user-data build/cka-cp1/network-config
ls -l /var/lib/cka-lab/*
qemu-img info --backing-chain /var/lib/cka-lab/disks/cka-cp1.qcow2
```

cloud-init only does OS plumbing — hostname/FQDN, static IP, `/etc/hosts`, your user + SSH key,
guest agent. **Everything Kubernetes is left for you.**

## 2. Look at the QEMU command before running it

```bash
./scripts/lab.sh cmd cka-cp1
```

| Part | Meaning |
|---|---|
| `-machine q35,accel=kvm -cpu host -smp 4 -m 8192` | modern chipset, KVM hardware acceleration, host CPU features |
| `-drive file=…/cka-cp1.qcow2,if=virtio` | the node's disk (virtio = fast paravirtual) |
| `-drive file=…/cka-cp1-seed.iso,media=cdrom` | cloud-init NoCloud seed |
| `-netdev tap,fd=3,vhost=on` + `-device virtio-net-pci,mac=…` | NIC wired to the macvtap device opened as fd 3 |
| `-serial unix:…console` | serial console you attach to with `lab.sh console` |
| `-monitor unix:…monitor` | QEMU monitor (used for clean ACPI shutdown) |
| `-chardev …qga` | channel for qemu-guest-agent |
| `-display none -daemonize -pidfile` | headless, background |

And the networking that `start` does before launching QEMU:
```bash
ip link add link eno1 name mvt-cka-cp1 type macvtap mode bridge
ip link set mvt-cka-cp1 address 52:54:00:c1:a0:01 up
# QEMU gets /dev/tap<ifindex of mvt-cka-cp1> as fd 3
```

## 3. Boot

Start the control plane first and watch it boot:
```bash
./scripts/lab.sh start cka-cp1
./scripts/lab.sh console cka-cp1     # Ctrl-] to leave; you'll see cloud-init run
```
Then the workers:
```bash
./scripts/lab.sh start all
./scripts/lab.sh status
```

> The VMs don't auto-start when gmk reboots (that would need a systemd unit on gmk). After a gmk
> reboot just run `./scripts/lab.sh start all`.

## 4. Verify (from your laptop — gmk can't reach the VMs over macvtap)

Add to the laptop's `/etc/hosts` (the `cka-*` lines of `build/hosts`):
```
192.168.1.201 cka-cp1.cka-practice.local cka-cp1
192.168.1.211 cka-w1.cka-practice.local  cka-w1
192.168.1.212 cka-w2.cka-practice.local  cka-w2
192.168.1.213 cka-w3.cka-practice.local  cka-w3
192.168.1.201 k8s-api.cka-practice.local k8s-api
```
and to `~/.ssh/config`:
```
Host cka-*
  User cka
  IdentityFile ~/.ssh/id_ed25519
```

```bash
ssh cka-cp1
cloud-init status --wait         # status: done
hostname -f                      # cka-cp1.cka-practice.local
grep PRETTY /etc/os-release      # Ubuntu 26.04 LTS
ip -br addr                      # 192.168.1.201/24 on the virtio NIC
ping -c1 cka-w1.cka-practice.local
ping -c1 k8s-api                 # -> 192.168.1.201
ping -c1 kubernetes.io           # internet via LAN gateway
```
Repeat on every node.

## 5. First snapshot — clean OS

```bash
# on gmk
./scripts/lab.sh stop all
./scripts/lab.sh snapshot 00-clean-os
./scripts/lab.sh start all
```
See [08-snapshots-and-reset.md](08-snapshots-and-reset.md).

## Troubleshooting

| Symptom | Check |
|---|---|
| `start` fails on `ip link add` | `HOST_NIC` in lab.env must be the wired NIC (`eno1`) |
| No IP / can't ping VM | `lab.sh console <node>` → `ip a`, `cloud-init status --long`, `journalctl -u systemd-networkd` |
| SSH "permission denied" | wrong `SSH_PUBKEY_FILE`; fix lab.env, then `lab.sh destroy <node>` + `prepare` + `start` (cloud-init runs once per disk) |
| Need console login | set `CONSOLE_PASSWORD_HASH` (`openssl passwd -6`) in lab.env and recreate the node |
