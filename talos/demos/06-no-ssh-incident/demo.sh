#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
assert_worker
assert_namespace
wait_ready
k rollout status deployment/heartbeat -n "$NAMESPACE" --timeout=60s
restore_needed=false
finish() {
    local status=$?
    trap - EXIT INT TERM
    if [[ "$restore_needed" == true ]]; then
        printf '\nRestoring worker kubelet configuration after interruption/failure...\n' >&2
        if ! t patch machineconfig --patch "@$HERE/recover.yaml" --mode no-reboot; then status=1; fi
        if ! wait_ready; then status=1; fi
    fi
    exit "$status"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
chapter 'Cel i kontekst: dwa API, jeden worker'
printf 't = talosctl with lab-only credentials, endpoint %s, node %s\n' "$ENDPOINT" "$NODE"
printf 'k = kubectl with the lab-only kubeconfig\n'
demo_t version
demo_k get nodes -o wide
chapter 'Wstrzykujemy awarie: bledny argument kubelet tylko na workerze'
run_demo cat "$HERE/fault.yaml"
demo_t patch machineconfig --patch "@$HERE/fault.yaml" --dry-run
# Set BEFORE the RPC: a lost reply can still mean the config was applied.
restore_needed=true
demo_t patch machineconfig --patch "@$HERE/fault.yaml" --mode no-reboot
run_demo wait_not_ready
demo_k get nodes
chapter 'Talos API dziala. Co wiemy o usludze?'
demo_t service kubelet
demo_t logs kubelet --tail 15
# Do not expose kernel logs: Docker Talos shares the host kernel.
demo_t containers --namespace cri
chapter 'Odkrywamy zasoby i ogladamy plan innej zmiany'
demo_t get rd kubeletstatuses.kubernetes.talos.dev
demo_t get kubeletstatuses.kubernetes.talos.dev
run_demo cat "$HERE/inspect-dry-run.yaml"
demo_t patch machineconfig --patch "@$HERE/inspect-dry-run.yaml" --dry-run
printf 'To tylko podglad etykiety. Nie naprawia blednego argumentu.\n'
chapter 'Poprawiamy konfiguracje i sprawdzamy wynik'
run_demo cat "$HERE/recover.yaml"
demo_t patch machineconfig --patch "@$HERE/recover.yaml" --dry-run
demo_t patch machineconfig --patch "@$HERE/recover.yaml" --mode no-reboot
run_demo wait_ready
demo_k rollout status deployment/heartbeat -n "$NAMESPACE" --timeout=120s
demo_k get pods -n "$NAMESPACE" -o wide
demo_k logs -n "$NAMESPACE" deployment/heartbeat --tail=5
restore_needed=false
printf '\nPASS: worker became non-Ready, Talos remained reachable, bad kubelet argument disabled, worker Ready and heartbeat readable.\n'
printf 'A kubelet outage does not necessarily stop existing containers. This was not an API-server outage.\n'
