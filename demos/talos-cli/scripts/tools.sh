#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${TALOS_VERSION:-v1.14.2}"
[[ "$VERSION" == v1.14.2 ]] || { printf 'This tool installer pins v1.14.2. Supply TALOSCTL for development builds.\n' >&2; exit 1; }
case "$(uname -s)/$(uname -m)" in
    Linux/x86_64) ASSET=talosctl-linux-amd64 ;;
    Linux/aarch64) ASSET=talosctl-linux-arm64 ;;
    Darwin/arm64) ASSET=talosctl-darwin-arm64 ;;
    Darwin/x86_64) ASSET=talosctl-darwin-amd64 ;;
    *) printf 'Unsupported platform; supply TALOSCTL.\n' >&2; exit 1 ;;
esac
umask 077
mkdir -p "$ROOT/.state/tools"
TMP="$(mktemp -d "$ROOT/.state/tools/download.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
URL="https://github.com/siderolabs/talos/releases/download/$VERSION"
curl --fail --location --retry 3 "$URL/$ASSET" -o "$TMP/$ASSET"
curl --fail --location --retry 3 "$URL/sha256sum.txt" -o "$TMP/sha256sum.txt"
python3 - "$TMP" "$ASSET" <<'PY'
import hashlib
from pathlib import Path
import sys
root, asset = Path(sys.argv[1]), sys.argv[2]
rows = [line.split() for line in (root / 'sha256sum.txt').read_text().splitlines()]
expected = next(parts[0] for parts in rows if parts[-1].lstrip('*').removeprefix('./') == asset)
actual = hashlib.sha256((root / asset).read_bytes()).hexdigest()
if expected != actual:
    raise SystemExit('Talos binary checksum mismatch')
print('Verified', asset, actual)
PY
chmod 755 "$TMP/$ASSET"
mv "$TMP/$ASSET" "$ROOT/.state/tools/talosctl"
"$ROOT/.state/tools/talosctl" version --client
