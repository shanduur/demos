#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
# Refuse unsafe or incomplete state before contacting any live infrastructure.
umask 077
if [[ -e "$LAB_ROOT" ]]; then
    require_owner
    if [[ -f "$LAB_ROOT/ready" ]]; then
        require_release_client
        command -v kubectl >/dev/null || fail 'kubectl is required.'
        load_lab
        k get nodes
        printf 'Reusing the owned lab.\n'
        exit 0
    fi
    fail 'Previous setup is incomplete. Inspect state, then run teardown.sh before recreating.'
fi
require_release_client
command -v kubectl >/dev/null || fail 'kubectl is required.'
case "$PROVIDER" in
    docker) docker info >/dev/null ;;
    qemu) command -v qemu-system-x86_64 >/dev/null || fail 'Install QEMU first.'; sudo -v ;;
    *) fail 'PROVIDER must be docker or qemu.' ;;
esac
# Refuse unrelated Docker names even when our local state is absent.
if [[ "$PROVIDER" == docker ]]; then
    if docker ps -a --format '{{.Names}}' | grep -q "^${CLUSTER_NAME}-"; then
        fail 'A cluster with this name exists outside this state directory.'
    fi
fi
mkdir -p "$(dirname "$LAB_ROOT")"
mkdir "$LAB_ROOT"
printf '%s\n' "talos-cli-demo-v1:$PROVIDER:$CLUSTER_NAME" > "$LAB_ROOT/owner"
export KUBECONFIG="$LAB_ROOT/kubeconfig"
if [[ "$PROVIDER" == docker ]]; then
    "$TALOSCTL" cluster create docker --name "$CLUSTER_NAME" --state "$LAB_ROOT/clusters" \
        --image ghcr.io/siderolabs/talos:v1.14.2 --subnet 10.79.0.0/24 \
        --workers 1 --talosconfig-destination "$LAB_ROOT/talosconfig"
else
    sudo env KUBECONFIG="$KUBECONFIG" "$TALOSCTL" cluster create qemu \
        --name "$CLUSTER_NAME" --state "$LAB_ROOT/clusters" --presets iso \
        --talos-version v1.14.2 --cidr 10.80.0.0/24 --workers 1 \
        --disks virtio:20GiB,virtio:10GiB --talosconfig-destination "$LAB_ROOT/talosconfig"
    sudo chown "$(id -u):$(id -g)" "$LAB_ROOT/talosconfig" "$KUBECONFIG"
fi
chmod 600 "$LAB_ROOT/talosconfig" "$KUBECONFIG"
printf 'ready\n' > "$LAB_ROOT/ready"
load_lab
k get nodes
