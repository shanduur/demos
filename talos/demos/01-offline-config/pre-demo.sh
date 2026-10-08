#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=../../scripts/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../scripts/common.sh"
require_release_client
umask 077
mkdir -p "$TALOS_ROOT/.state/offline"
"$TALOSCTL" gen config talos-cli-offline https://192.0.2.2:6443 \
    --output-dir "$TALOS_ROOT/.state/offline" --output-types worker --force
printf 'Prepared an offline worker config. No cluster was contacted.\n'
