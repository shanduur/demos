#!/usr/bin/env bash
# Disposable Docker lab only. Sourcing this file does not mutate the cluster.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../scripts/common.sh
source "$HERE/../../scripts/common.sh"
[[ "$PROVIDER" == docker ]] || fail 'This incident requires the disposable Docker lab, not QEMU or production.'
require_release_client
command -v python3 >/dev/null || fail 'Install python3 before running this demo.'
command -v kubectl >/dev/null || fail 'Install kubectl before running this demo.'
load_lab
NAMESPACE=talos-no-ssh-demo
WORKER_NAME=talos-cli-demo-docker-worker-1
export NODE ENDPOINT
# t/k include explicit lab credentials and targets; render readable commands.
demo_t() { run_demo t "$@"; }
demo_k() { run_demo k "$@"; }
assert_worker() {
    local worker
    worker="$(k get node "$WORKER_NAME" -o json)" || return 1
    if ! python3 -c '
import json, sys
node = json.load(sys.stdin)
labels = node["metadata"].get("labels", {})
ips = [a["address"] for a in node["status"]["addresses"] if a["type"] == "InternalIP"]
valid = node["metadata"]["name"] == sys.argv[2]
valid = valid and ips == [sys.argv[1]]
valid = valid and "node-role.kubernetes.io/control-plane" not in labels
valid = valid and "node-role.kubernetes.io/master" not in labels
sys.exit(0 if valid else 1)
' "$NODE" "$WORKER_NAME" <<< "$worker"; then
        fail 'Refusing target: not the owned worker, address mismatch, or control-plane label present.'
    fi
    [[ "$(docker inspect "$WORKER_NAME" --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')" == "$NODE" ]] || fail 'Docker worker does not match Talos target.'
}
assert_namespace() {
    [[ "$(k get namespace "$NAMESPACE" -o 'jsonpath={.metadata.labels.app\.kubernetes\.io/part-of}')" == "$NAMESPACE" ]] || fail 'Refusing namespace without the demo ownership label.'
}
wait_not_ready() {
    local deadline=$((SECONDS + 120)) ready
    while (( SECONDS < deadline )); do
        ready="$(k get node "$WORKER_NAME" -o 'jsonpath={.status.conditions[?(@.type=="Ready")].status}')" || return 1
        if [[ "$ready" == False || "$ready" == Unknown ]]; then
            printf 'Observed worker Ready=%s\n' "$ready"
            return 0
        fi
        sleep 2
    done
    printf 'Worker never became non-Ready within 120s. Restore kubelet and inspect the lab.\n' >&2
    return 1
}
wait_ready() {
    k wait --for=condition=Ready "node/$WORKER_NAME" --timeout=180s
}
chapter() { printf '\n=== %s ===\n' "$*"; }
