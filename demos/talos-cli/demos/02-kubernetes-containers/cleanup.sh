#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=../../scripts/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../scripts/common.sh"
require_release_client
load_lab
if k get namespace talos-cli-demo >/dev/null 2>&1; then
    [[ "$(k get namespace talos-cli-demo -o 'jsonpath={.metadata.labels.app\.kubernetes\.io/part-of}')" == talos-cli-demo ]] || fail 'Namespace ownership does not match.'
    k delete namespace talos-cli-demo --wait=true --timeout=120s
fi
