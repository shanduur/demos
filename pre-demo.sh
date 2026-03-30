#!/usr/bin/env bash

set -e

###############################################################################
# pre-demo.sh - Environment Setup Script
#
# This script builds and pushes all required images to the local registry
# before the demo starts. It should be run silently in the background.
#
# Usage: ./pre-demo.sh
###############################################################################

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TALOS_DIR="/home/shanduur/Repos/shanduur/talos"
IMAGE_REGISTRY="127.0.0.1:5005"

echo "Starting pre-demo environment setup..."

cd "${TALOS_DIR}"

echo "Building and pushing installer-base..."
make installer-base IMAGE_REGISTRY=${IMAGE_REGISTRY} PUSH=true

echo "Building and pushing imager and talos..."
make imager talos IMAGE_REGISTRY=${IMAGE_REGISTRY} PUSH=true

echo "Building installer..."
make installer IMAGE_REGISTRY=${IMAGE_REGISTRY} PUSH=true

echo "Building initramfs, kernel, and talosctl..."
make initramfs kernel talosctl IMAGE_REGISTRY=${IMAGE_REGISTRY} PUSH=true

cd "${TALOS_DIR}/_out"
export TALOSCTL="${TALOS_DIR}/_out/talosctl-linux-amd64"
export TALOS_VERSION=$(${TALOSCTL} version --client --short | awk '{v=$2} END {print v}')

cat <<EOF > images.txt
docker.io/library/nginx:1.29.7
docker.io/library/busybox:1.37.0
127.0.0.1:5005/siderolabs/installer:v1.13.0-alpha.2-88-g11ab0a8c5
127.0.0.1:5005/siderolabs/installer:v1.13.0-alpha.2-89-g087ced85f
ghcr.io/siderolabs/flannel:v0.28.1
ghcr.io/siderolabs/kubelet:v1.36.0-beta.0
registry.k8s.io/coredns/coredns:v1.14.2
registry.k8s.io/etcd:v3.6.9
registry.k8s.io/kube-apiserver:v1.36.0-beta.0
registry.k8s.io/kube-controller-manager:v1.36.0-beta.0
registry.k8s.io/kube-proxy:v1.36.0-beta.0
registry.k8s.io/kube-scheduler:v1.36.0-beta.0
registry.k8s.io/networking/kube-network-policies:v1.0.0
registry.k8s.io/pause:3.10.1
EOF
cp "${TALOS_DIR}/_out/images.txt" "${SCRIPT_DIR}/images.txt"


echo "Pulling and pushing images to local registry..."
cat images.txt | "${TALOSCTL}" images cache-create --images=- --image-cache-path=cache --force --layout=flat

echo "Pre-demo setup complete!"
