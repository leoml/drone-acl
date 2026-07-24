#!/bin/bash
set -euo pipefail

echo "==> Building Drone image..."
docker build -t drone-acl:latest /vagrant

echo "==> Importing image into k3s..."
docker save drone-acl:latest | sudo k3s ctr images import -

echo "==> Applying namespace..."
kubectl apply -f /vagrant/k8s/namespace.yml

echo "==> Creating ConfigMap from test files..."
kubectl -n drone create configmap acl-map \
  --from-file=acl-map.yml=/vagrant/tests/acl-map.yml \
  --from-file=http-code-map.yml=/vagrant/tests/http-code-map.yml \
  --from-file=string-map.yml=/vagrant/tests/string-map.yml \
  --dry-run=client -o yaml | kubectl apply -f -

echo "==> Deleting previous job (if exists)..."
kubectl -n drone delete job drone-acl-test --ignore-not-found

echo "==> Creating new job..."
kubectl apply -f /vagrant/k8s/job.yml

echo "==> Waiting for completion..."
kubectl -n drone wait --for=condition=complete job/drone-acl-test --timeout=120s

echo ""
echo "==> Results:"
kubectl -n drone logs job/drone-acl-test
