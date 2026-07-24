#!/bin/bash
set -euo pipefail

echo "==> Updating system..."
apt-get update -qq
apt-get install -y -qq curl docker.io

echo "==> Starting Docker..."
systemctl enable --now docker
usermod -aG docker vagrant

echo "==> Installing k3s (lightweight, no traefik/servicelb)..."
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--write-kubeconfig-mode 644 --disable traefik --disable servicelb --disable metrics-server" sh -

echo "==> Waiting for k3s to be ready..."
sleep 10
until kubectl get nodes | grep -q " Ready"; do
  echo "    Waiting for node to become Ready..."
  sleep 5
done

echo "==> Configuring kubectl for vagrant user..."
mkdir -p /home/vagrant/.kube
cp /etc/rancher/k3s/k3s.yaml /home/vagrant/.kube/config
chown -R vagrant:vagrant /home/vagrant/.kube
echo 'export KUBECONFIG=/home/vagrant/.kube/config' >> /home/vagrant/.bashrc

echo "==> Building Drone image..."
cd /vagrant
docker build -t drone-acl:latest .
docker save drone-acl:latest | k3s ctr images import -

echo "==> Deploying Drone to the cluster..."
kubectl apply -f /vagrant/k8s/namespace.yml
kubectl -n drone create configmap acl-map \
  --from-file=acl-map.yml=/vagrant/tests/acl-map.yml \
  --from-file=http-code-map.yml=/vagrant/tests/http-code-map.yml \
  --from-file=string-map.yml=/vagrant/tests/string-map.yml \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f /vagrant/k8s/job.yml

echo ""
echo "==> Provisioning complete!"
echo "    Access with: vagrant ssh"
echo "    View results: kubectl -n drone logs job/drone-acl-test"
