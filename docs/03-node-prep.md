# 03 — Prepare every node (runtime + kubeadm/kubelet/kubectl)

Run this on **all four nodes** (`cka-cp1`, `cka-w1`, `cka-w2`, `cka-w3`).
Type it — don't paste blocks blindly. This is the part the exam expects you to understand.

Reference (allowed in the exam): <https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/>
and <https://kubernetes.io/docs/setup/production-environment/container-runtimes/>

```bash
ssh cka-cp1      # then repeat for each node
sudo -i          # the exam also has you work as root on nodes
K8S_MINOR=v1.35  # same as lab.env
```

## 1. Sanity checks

```bash
hostname -f                          # <node>.cka-practice.local
cat /sys/class/dmi/id/product_uuid   # must be unique per node
ip link show | grep ether            # MAC must be unique per node
nproc; free -m                       # ≥2 CPU, ≥1700 MB on the control plane
```

## 2. Swap off

```bash
swapon --show                        # cloud images normally have none
swapoff -a
sed -ri '/\sswap\s/s/^#?/#/' /etc/fstab
```
(kubelet can run with swap since 1.28+, but the classic exam setup has it off.)

## 3. Kernel modules & sysctls

```bash
cat <<EOF | tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF
modprobe overlay
modprobe br_netfilter

cat <<EOF | tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sysctl --system

lsmod | grep -E 'overlay|br_netfilter'
sysctl net.ipv4.ip_forward net.bridge.bridge-nf-call-iptables
```

## 4. Container runtime: containerd

```bash
apt-get update
apt-cache policy containerd          # note the version (26.04 ships containerd 2.x)
apt-get install -y containerd

mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
```

Set the **systemd cgroup driver** (must match kubelet):
```bash
grep -n 'SystemdCgroup' /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
grep -n 'SystemdCgroup' /etc/containerd/config.toml     # -> true
```
If the key isn't present at all, add `SystemdCgroup = true` under the runc options section
(`[plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runc.options]` in containerd 2.x,
`[plugins."io.containerd.grpc.v1.cri".containerd.runtimes.runc.options]` in 1.x).

Check the pause (sandbox) image — kubeadm will warn if it differs from what it expects:
```bash
grep -n -E 'sandbox|pause' /etc/containerd/config.toml
```
(After installing kubeadm in step 5: `kubeadm config images list | grep pause` and make them match.)

```bash
systemctl restart containerd
systemctl enable containerd
systemctl status containerd --no-pager
```

## 5. kubeadm, kubelet, kubectl from pkgs.k8s.io

```bash
apt-get install -y ca-certificates curl gpg
mkdir -p -m 755 /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/Release.key" \
  | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/ /" \
  | tee /etc/apt/sources.list.d/kubernetes.list

apt-get update
apt-cache madison kubeadm | head          # see available patch versions
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl     # upgrades are a deliberate exam task
systemctl enable kubelet                  # it will crash-loop until kubeadm init/join — expected

kubeadm version -o short
kubectl version --client
```

## 6. crictl config

```bash
cat <<EOF | tee /etc/crictl.yaml
runtime-endpoint: unix:///run/containerd/containerd.sock
image-endpoint: unix:///run/containerd/containerd.sock
timeout: 10
EOF
crictl info | head -20
```

## 7. Quality of life (do the same in the exam's first minute)

As your normal user (`exit` from root):
```bash
cat <<'EOF' >> ~/.bashrc
source <(kubectl completion bash)
alias k=kubectl
complete -o default -F __start_kubectl k
export do="--dry-run=client -o yaml"
export now="--force --grace-period 0"
EOF
cat <<'EOF' > ~/.vimrc
set expandtab tabstop=2 shiftwidth=2
EOF
```

## 8. Snapshot

When **all four** nodes are done:
```bash
# on gmk
./scripts/lab.sh stop all
./scripts/lab.sh snapshot 10-k8s-prereqs
./scripts/lab.sh start all
```
This is the snapshot you'll revert to whenever you want to redo `kubeadm init` from scratch.
