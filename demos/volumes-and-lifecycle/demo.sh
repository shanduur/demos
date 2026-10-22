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
p "# Talos Volumes and Lifecycle Demo"
p "# ==========================================="

# Set TALOSCTL path and version (run in talos directory)
cd "${TALOS_DIR}"
export TALOSCTL="${TALOS_DIR}/_out/talosctl-linux-amd64"
export TALOS_VERSION="v1.13.0-alpha.2-88-g11ab0a8c5"

#==============================================================================
# SECTION: Create Cluster
#==============================================================================
p "# Let's create the cluster:"

cd "${TALOS_DIR}"
pei "sudo --preserve-env=HOME ${TALOSCTL} cluster create dev \
--provisioner=qemu \
--cidr=172.20.0.0/24 \
--install-image=127.0.0.1:5005/siderolabs/installer:${TALOS_VERSION} \
--iso-path='_out/metal-amd64.iso' \
--controlplanes 3 \
--workers 2 \
--with-bootloader=false \
--with-apply-config \
--disk-preallocate=false \
--registry-mirror docker.io=http://172.20.0.1:5000 \
--registry-mirror registry.k8s.io=http://172.20.0.1:5001 \
--registry-mirror gcr.io=http://172.20.0.1:5003 \
--registry-mirror ghcr.io=http://172.20.0.1:5004 \
--registry-mirror 127.0.0.1:5005=http://172.20.0.1:5005 \
--extra-disks=1 \
--extra-disks-size=10240 \
--extra-disks-drivers=virtiofs \
--extra-disks-tags=Data"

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
# SECTION: Volumes
#==============================================================================
p "# Now let's configure volumes (directory and virtiofs):"

cd "${SCRIPT_DIR}"

pei "cat patches/directory.yaml | yq"

pei "${TALOSCTL} -n=172.20.0.5 patch machineconfig --patch=patches/directory.yaml"
pei "${TALOSCTL} -n=172.20.0.5 ls /var/mnt"
pei "${TALOSCTL} -n=172.20.0.5 get volumestatuses"

pei "cat patches/virtiofs.yaml | yq"

pei "${TALOSCTL} -n=172.20.0.6 patch machineconfig --patch=patches/virtiofs.yaml"
pei "${TALOSCTL} -n=172.20.0.6 ls /var/mnt"
pei "${TALOSCTL} -n=172.20.0.6 get volumestatuses"

#==============================================================================
# SECTION: Upgrade
#==============================================================================
p "# Let's upgrade the cluster to a newer version:"

pei "${TALOSCTL} -n=172.20.0.2 upgrade -i 127.0.0.1:5005/siderolabs/installer:v1.13.0-alpha.2-89-g087ced85f --progress=plain"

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
p "# The Talos cluster is now running."
