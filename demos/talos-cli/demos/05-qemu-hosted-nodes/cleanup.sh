#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROVIDER=qemu bash "$HERE/../../scripts/teardown.sh"
