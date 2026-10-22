#!/usr/bin/env bash
# Shared demo presentation and targeting. No cluster changes occur on source.
TALOS_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROVIDER="${PROVIDER:-docker}"
CLUSTER_NAME="talos-cli-demo-${PROVIDER}"
LAB_ROOT="${LAB_ROOT:-$TALOS_ROOT/.state/$PROVIDER}"
TALOSCTL="${TALOSCTL:-$TALOS_ROOT/.state/tools/talosctl}"
# shellcheck source=../../../lib/demo-magic.sh
# Demo-magic unsets TYPE_SPEED for -d and reads it before returning.
set +u
source "$TALOS_ROOT/../../lib/demo-magic.sh" -d -n
export TYPE_SPEED="${DEMO_TYPING_SPEED:-}"
export DEMO_PROMPT='$ '
set -u
# Upstream run_cmd resets stty after eval, masking errors and requiring a TTY.
# Keep its p/pe renderer, but execute without changing terminal state.
run_cmd() { eval "$1"; }
demo() { pe "$1"; }
run_demo() { local command; printf -v command '%q ' "$@"; demo "$command"; }
demo_t() { run_demo "$TALOSCTL" --talosconfig "$TALOSCONFIG" --endpoints "$ENDPOINT" --nodes "$NODE" "$@"; }
demo_k() { run_demo kubectl --kubeconfig "$KUBECONFIG" "$@"; }
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
require_client() {
    command -v "$TALOSCTL" >/dev/null || fail "Set TALOSCTL to an executable or run make tools."
}
require_release_client() {
    require_client
    local version
    version="$("$TALOSCTL" version --client)"
    [[ "$version" =~ Tag:[[:space:]]+v1\.14\.2([[:space:]]|$) ]] || fail 'Stable demos require talosctl v1.14.2.'
}
require_owner() {
    [[ ! -L "$LAB_ROOT" ]] || fail 'Refusing symlinked lab state.'
    [[ -f "$LAB_ROOT/owner" ]] || fail "Missing lab ownership marker in $LAB_ROOT."
    [[ "$(< "$LAB_ROOT/owner")" == "talos-cli-demo-v1:$PROVIDER:$CLUSTER_NAME" ]] || fail 'Invalid lab ownership marker.'
}
load_lab() {
    require_owner
    [[ -f "$LAB_ROOT/ready" ]] || fail 'Run scripts/setup.sh first.'
    export TALOSCONFIG="$LAB_ROOT/talosconfig" KUBECONFIG="$LAB_ROOT/kubeconfig"
    if [[ "$PROVIDER" == docker ]]; then
        NODE=10.79.0.3; ENDPOINT=10.79.0.2
    elif [[ "$PROVIDER" == qemu ]]; then
        NODE=10.80.0.3; ENDPOINT=10.80.0.2
    else
        fail 'PROVIDER must be docker or qemu.'
    fi
    export NODE ENDPOINT
}
t() { "$TALOSCTL" --talosconfig "$TALOSCONFIG" --endpoints "$ENDPOINT" --nodes "$NODE" "$@"; }
k() { kubectl --kubeconfig "$KUBECONFIG" "$@"; }
wait_for() {
    local attempt
    for ((attempt=0; attempt<60; attempt++)); do
        if "$@"; then return 0; fi
        sleep 2
    done
    fail "Timed out waiting for: $*"
}
