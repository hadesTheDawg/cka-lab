# 01 — The host (gmk): read-only checks

**Rule for this lab: gmk itself is not reconfigured.** No packages installed, no NetworkManager /
firewalld / sysctl changes, RKE2 and Docker left alone. Everything runs as plain QEMU processes.

The lab only ever creates:
| What | Where | Lifetime |
|---|---|---|
| Base image, VM disks, seed ISOs, sockets | `$LAB_DIR` (default `/var/lib/cka-lab`) | until you delete it |
| One **macvtap** interface per running VM (`mvt-cka-cp1`, …) on `eno1` | kernel net devices | created at VM start, deleted at VM stop |

Remove the lab completely with `scripts/lab.sh destroy all && rm -rf /var/lib/cka-lab`.

## gmk as found

| Item | Value |
|---|---|
| OS | openSUSE Tumbleweed |
| CPU / RAM / disk | Ryzen AI Max+ 395 (32 threads, AMD-V) / 62 GB / ~1.5 TB free (btrfs) |
| LAN NIC | `eno1`, 192.168.1.0/24, gateway 192.168.1.1 (Wi-Fi unused) |
| Already installed and used by the lab | `qemu-system-x86_64` 11.1, `qemu-img`, `mkisofs`, `socat`, `curl`, `ip` |
| Left alone | RKE2, Docker, firewalld, SELinux (enforcing), NetworkManager |

## How "bridged" networking works without a host bridge

Each VM gets a **macvtap** device in `bridge` mode on top of `eno1`. The VM's virtio NIC has its own
MAC (`52:54:00:c1:a0:xx`) and its own static LAN IP — to the router and your laptop it's just another
machine on the wire, exactly like a VirtualBox "bridged adapter".

```
 LAN switch ── eno1 (gmk, 192.168.1.9)
                ├── mvt-cka-cp1 ── cka-cp1  192.168.1.201
                ├── mvt-cka-w1  ── cka-w1   192.168.1.211
                ├── mvt-cka-w2  ── cka-w2   192.168.1.212
                └── mvt-cka-w3  ── cka-w3   192.168.1.213
```

Why macvtap instead of a Linux bridge `br0`:
- A bridge would mean moving gmk's IP off `eno1` and editing NetworkManager — host changes.
- macvtap frames bypass the host's netfilter, so firewalld and the `br_netfilter` setting RKE2 left
  behind don't interfere.

**Trade-off:** with macvtap, **gmk itself cannot talk to the VMs** (the VMs can talk to each other and to
everything else on the LAN). Work on the cluster from your laptop — which is how you'd SSH into exam
nodes anyway.

## Read-only checks

```bash
ssh root@gmk
grep -c svm /proc/cpuinfo                  # > 0  (AMD-V)
ls -l /dev/kvm /dev/vhost-net              # both exist
qemu-system-x86_64 --version
which qemu-img mkisofs socat curl          # all present
ip -br addr show eno1                      # wired, UP, on the LAN
free -g                                    # 32 GB for 4×8 GB VMs is fine
```

Check the 4 lab IPs are free and outside your router's DHCP pool:
```bash
for i in 201 211 212 213; do ping -c1 -W1 192.168.1.$i >/dev/null && echo ".$i IN USE" || echo ".$i free"; done
```

## Don't mix up kubectl

gmk's `PATH` includes `/var/lib/rancher/rke2/bin` (RKE2's `kubectl`). Never run lab `kubectl`
commands on gmk — use the lab nodes or your laptop with a separate kubeconfig.

## Get this repo onto gmk

```bash
git clone <your-repo-url> /root/cka && cd /root/cka
git config core.hooksPath .githooks
cp lab.env.example lab.env && vi lab.env
```

Copy **your laptop's public key** to gmk so cloud-init can authorise it on the VMs:
```bash
# on the laptop
scp ~/.ssh/id_ed25519.pub root@gmk:/root/cka-laptop.pub
```
and set `SSH_PUBKEY_FILE="/root/cka-laptop.pub"` in `lab.env`.

Next: [02-create-vms.md](02-create-vms.md)
