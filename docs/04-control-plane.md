# 04 — Initialise the control plane (cka-cp1)

Reference: <https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/>

```bash
ssh cka-cp1
sudo -i
```
## Pre-Flight: Ease of life features
```bash
echo 'source <(kubectl completion bash)' >> ~/.bashrc
snap install yaml-language-server
curl -fLo ~/.vim/autoload/plug.vim --create-dirs \
    https://githubusercontent.com
curl -fLo ~/.vim/autoload/plug.vim --create-dirs \
  https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
cat <<'EOF' >> ~/.vim/plugged
call plug#begin('~/.vim/plugged')
Plug 'prabirshrestha/vim-lsp'
Plug 'mattn/vim-lsp-settings'
Plug 'prabirshrestha/asyncomplete.vim'
Plug 'prabirshrestha/asyncomplete-lsp.vim'
call plug#end()

" Enable Kubernetes schema matching for YAML files
let g:lsp_settings = {
\  'yaml-language-server': {
\    'workspace_config': {
\      'yaml': {
\        'schemas': {
\          'kubernetes': '/*.yaml'
\        }
\      }
\    }
\  }
\}
EOF
```

## 1. Pre-pull images (optional, shows what the control plane is made of)

```bash
kubeadm config images list
kubeadm config images pull
crictl images
kubeadm config print init-defaults # Print the kube system defaults of the currently installed version 
```

## 2. Write a kubeadm config

Write it in `/root/kubeadm-config.yaml` (on the node — not in the repo). Replace the IP with cka-cp1's.

```yaml
apiVersion: kubeadm.k8s.io/v1beta4
kind: InitConfiguration
localAPIEndpoint:
  advertiseAddress: 192.168.1.201
  bindPort: 6443
nodeRegistration:
  name: cka-cp1
  criSocket: unix:///run/containerd/containerd.sock
---
apiVersion: kubeadm.k8s.io/v1beta4
kind: ClusterConfiguration
clusterName: cka-practice
kubernetesVersion: v1.35.0          # set to: kubeadm version -o short
controlPlaneEndpoint: k8s-api.cka-practice.local:6443
networking:
  dnsDomain: cluster.local
  podSubnet: 10.244.0.0/16
  serviceSubnet: 10.96.0.0/12
apiServer:
  certSANs:
    - k8s-api.cka-practice.local
    - cka-cp1.cka-practice.local
    - 192.168.1.201
---
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
cgroupDriver: systemd
```

Compare with the defaults so you know what you changed:
```bash
kubeadm config print init-defaults | less
```

> The flag-only equivalent (good to know, the exam may phrase it this way):
> `kubeadm init --control-plane-endpoint k8s-api.cka-practice.local:6443 --pod-network-cidr 10.244.0.0/16 --apiserver-advertise-address 192.168.1.201 --apiserver-cert-extra-sans k8s-api.cka-practice.local`

## 3. Init

```bash
kubeadm init --config /root/kubeadm-config.yaml | tee /root/kubeadm-init.log
```

Read the output. It prints:
- how to set up kubeconfig
- a `kubeadm join ... --token ... --discovery-token-ca-cert-hash sha256:...` command for workers

> ⚠️ The token and CA hash are **credentials**. Keep them on the node (`/root/kubeadm-init.log`)
> — never paste them into this repo. Tokens expire after 24 h anyway; you can always mint a new one
> with `kubeadm token create --print-join-command`.

## 4. kubeconfig for your user

```bash
exit   # back to the cka user
mkdir -p ~/.kube
sudo cp /etc/kubernetes/admin.conf ~/.kube/config
sudo chown "$(id -u):$(id -g)" ~/.kube/config
kubectl get nodes          # NotReady — no CNI yet
kubectl get pods -A        # coredns Pending — expected until CNI
```

## 5. Look around (this is exam material)

```bash
ls /etc/kubernetes/manifests/                 # static pods: etcd, apiserver, controller-manager, scheduler
sudo cat /etc/kubernetes/manifests/kube-apiserver.yaml | less
ls /etc/kubernetes/pki/ /etc/kubernetes/pki/etcd/
sudo kubeadm certs check-expiration
cat /var/lib/kubelet/config.yaml | less
systemctl cat kubelet
sudo crictl ps
```

Next: [05-cni-calico.md](05-cni-calico.md)
