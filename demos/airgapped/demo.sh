#!/usr/bin/env bash

###############################################################################
# Usage: ./demo.sh [-d] [-n] [-w <seconds>]
#   -d  Disable simulated typing (debug mode)
#   -n  No wait - auto-proceed without waiting for ENTER
#   -w  Wait max <seconds> before auto-proceeding
###############################################################################

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TALOS_DIR="/home/shanduur/Repos/shanduur/talos"

# Include DemoMagic
cd "${SCRIPT_DIR}"
. "${SCRIPT_DIR}/../../lib/demo-magic.sh"

# Configure DemoMagic options for fully automatic demo
# Use -n for no-wait mode (automatic execution)
# Use -d for debug (no typing simulation)

###############################################################################
# Configuration
###############################################################################

# Custom prompt
DEMO_PROMPT="${GREEN}\$ ${COLOR_RESET}"

# Speed at which to simulate typing (higher = faster)
TYPE_SPEED=30

# Auto-proceed timeout (0 = wait for ENTER, >0 = auto-continue after N seconds)
PROMPT_TIMEOUT=1

###############################################################################
# Demo Execution
###############################################################################

# Hide the evidence - clear screen
clear

#==============================================================================
# SECTION: Introduction
#==============================================================================
p "# Airgapped Talos Cluster Demo"
p "# ==========================================="

#==============================================================================
# SECTION: Pre-built Images
#==============================================================================
p "# These images were pre-pulled to local registry cache:"

pei "cat images.txt"

#==============================================================================
# SECTION: Image Cache Certificate Generation
#==============================================================================
p "# Now let's generate the image cache certificates:"

# Set TALOSCTL path and version (run in talos directory)
cd "${TALOS_DIR}"
export TALOSCTL="${TALOS_DIR}/_out/talosctl-linux-amd64"
export TALOS_VERSION="v1.13.0-alpha.2-88-g11ab0a8c5"

cd "${TALOS_DIR}/_out"
# Generate image cache certificates
pei "${TALOSCTL} image cache-cert-gen \
--advertised-address 127.0.0.1,172.20.0.1,100.73.199.97 \
--advertised-name localhost,builder,builder.tail4d421.ts.net"

#==============================================================================
# SECTION: Show Pre-created Patches
#==============================================================================
cd "${SCRIPT_DIR}"

p "# Let's look at the patches we'll use:"

# Show patches
pei "cat patches/airgapped-timesync.yaml | yq"
pei "cat patches/airgapped-dns.yaml | yq"
pei "cat patches/cluster-discovery.yaml | yq"
pei "cat patches/registry-mirrors.yaml | yq"

cd "${TALOS_DIR}"

# Show image-cache-patch.yaml patch
pei "cat _out/image-cache-patch.yaml | yq"

#==============================================================================
# SECTION: Create Airgapped Cluster
#==============================================================================
p "# Let's create the airgapped cluster:"

cd "${TALOS_DIR}"
pei "sudo --preserve-env=HOME ${TALOSCTL} cluster create dev \
--provisioner=qemu \
--with-cluster-discovery=false \
--airgapped \
--cidr=172.20.0.0/24 \
--install-image=172.20.0.1:12000/siderolabs/installer:${TALOS_VERSION} \
--controlplanes 3 \
--workers 2 \
--with-bootloader=false \
--disk-preallocate=false \
--with-cluster-discovery=false \
--config-patch='hack/test/patches/airgapped-timesync.yaml' \
--config-patch='_out/image-cache-patch.yaml' \
--image-cache-path='_out/cache' \
--image-cache-tls-cert-file='_out/tls.crt' \
--image-cache-tls-key-file='_out/tls.key' \
--image-cache-port=12000 \
--registry-mirror=docker.io=https://172.20.0.1:12000 \
--registry-mirror=registry.k8s.io=https://172.20.0.1:12000 \
--registry-mirror=gcr.io=https://172.20.0.1:12000 \
--registry-mirror=ghcr.io=https://172.20.0.1:12000 \
--registry-mirror=127.0.0.1:5005=https://172.20.0.1:12000"

cleanupCluster() {
    echo "Cleaning up cluster..."
    sudo --preserve-env=HOME ${TALOSCTL} cluster destroy --force
}
trap cleanupCluster EXIT

#==============================================================================
# SECTION: Verify Cluster
#==============================================================================
p "# Setup kubeconfig and verify cluster:"

export KUBECONFIG_DIR=$(mktemp -d)
pei "export KUBECONFIG_DIR=${KUBECONFIG_DIR}"

cleanupKubeconfig() {
    cleanupCluster
    echo "Cleaning up kubeconfig..."
    rm -rf "${KUBECONFIG_DIR}"
}
trap cleanupKubeconfig EXIT

pei "sudo --preserve-env=HOME ${TALOSCTL} kubeconfig ${KUBECONFIG_DIR}/config -n=172.20.0.2 -f && sudo chmod 644 ${KUBECONFIG_DIR}/config"

pei "kubectl --kubeconfig=${KUBECONFIG_DIR}/config get nodes"

#==============================================================================
# SECTION: Deploy Nginx Application
#==============================================================================
p "# Now let's deploy an application (nginx):"

cd "${SCRIPT_DIR}"

pei "kubectl --kubeconfig=${KUBECONFIG_DIR}/config apply -f apps/nginx.yaml"

pei "kubectl --kubeconfig=${KUBECONFIG_DIR}/config get pods -o wide"

#==============================================================================
# SECTION: Port Forward
#==============================================================================
p "# Port forward to access nginx:"

pei "kubectl --kubeconfig=${KUBECONFIG_DIR}/config port-forward svc/nginx --address=100.73.199.97,localhost 8080:80 2>&1 >/dev/null &"

# kill kubectl port-forward after demo
cleanupPortforward() {
    cleanupKubeconfig
    echo "Cleaning up port-forward..."
    pkill -f "kubectl --kubeconfig=${KUBECONFIG_DIR}/config port-forward"
}
trap cleanupPortforward EXIT

# Test access to nginx
pei "curl -vfsSL http://localhost:8080"

# Execute some queries in the containers on the cluster to show it's working and it is airgapped
# e.g. (no access to external internet)
p "# Let's verify the cluster is airgapped by trying to access an external site from within a pod:"
pei "kubectl --kubeconfig=${KUBECONFIG_DIR}/config run -i --rm --restart=Never busybox --image=docker.io/library/busybox:1.37.0 --command -- sh -c 'ping -c 4 -w 5 -W 5 -t 5 google.com' || true"

# Some functions (instead of alias) to run kubectl with the correct kubeconfig
k() {
    kubectl --kubeconfig="${KUBECONFIG_DIR}/config" $@
}
t() {
    sudo --preserve-env=HOME "${TALOSCTL}" $@
}
tn() {
    local node="${1}"
    shift
    t --nodes="172.20.0.${node}" $@
}

repl

#==============================================================================
# Conclusion
#==============================================================================
p "# Demo Complete!"
p "# The airgapped Talos cluster is now running with nginx deployed."
