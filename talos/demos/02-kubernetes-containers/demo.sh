#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../scripts/common.sh
source "$HERE/../../scripts/common.sh"
require_release_client
load_lab
# Refuse to adopt an unrelated namespace with the same name.
if k get namespace talos-cli-demo >/dev/null 2>&1; then
    [[ "$(k get namespace talos-cli-demo -o 'jsonpath={.metadata.labels.app\.kubernetes\.io/part-of}')" == talos-cli-demo ]] || fail 'Demo namespace exists without our ownership label.'
fi
run_demo cat "$HERE/workload.yaml"
demo_k apply -f "$HERE/workload.yaml"
demo_k rollout status deployment/heartbeat -n talos-cli-demo --timeout=180s
demo_k get pods -n talos-cli-demo -o wide
demo_k logs -n talos-cli-demo deployment/heartbeat --tail=5
# Workload may land on the controlplane; inspect both nodes explicitly.
NODE="$ENDPOINT,$NODE"
demo_t containers --namespace cri
demo_t image list --namespace cri
printf 'Workload retained. Cleanup removes only the owned demo namespace.\n'
