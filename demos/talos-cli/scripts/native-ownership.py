"""Local ownership proofs, bound to an observed COSI resource incarnation.

Unit tests supply synthetic resources intentionally. Runtime input must come from
actual `talosctl get <type> <id> -o json`, never an expected fixture.
"""
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import uuid


def host_identity(resource):
    value = uuid.UUID(resource["spec"]["uuid"])
    if value.bytes in (bytes(16), b"\xff" * 16):
        raise ValueError("Host needs a usable, unique SMBIOS UUID")
    return str(value)


def proof(resource, node, config, name, kind, host_uuid):
    metadata = resource["metadata"]
    identity = {key: metadata[key] for key in ("namespace", "type", "id", "created")}
    if identity["id"] != name or not all(isinstance(v, str) and v for v in identity.values()):
        raise ValueError("Missing or mismatched observed resource identity")
    spec = resource["spec"]
    if not isinstance(spec, dict):
        raise ValueError("Resource spec is not an object")
    if kind == "library":
        if spec.get("ready") is not True or not spec.get("path") or not spec.get("volumeID"):
            raise ValueError("Library is not ready on an actual backing volume")
        # Uploaded file fingerprints change; backing identity must not.
        spec = {key: spec[key] for key in ("volumeID", "path")}
    elif kind != "vm":
        raise ValueError("Unknown ownership kind")
    digest = hashlib.sha256(json.dumps(spec, sort_keys=True, separators=(",", ":")).encode()).hexdigest()
    return {"format": 2, "kind": kind, "node": node, "config": config, "hostUUID": host_uuid,
            "identity": identity, "specSHA256": digest}


def main():
    if sys.argv[1:] == ["host"]:
        data = sys.stdin.read().strip()
        if not data:
            raise ValueError("No SystemInformation UUID is available; this host mode cannot authorize native cleanup")
        print(host_identity(json.loads(data)))
        return
    action, filename, node, config, name, kind, host_uuid = sys.argv[1:]
    owner = Path(filename)
    if action == "target":
        recorded = json.loads(owner.read_text())
        if (recorded.get("node"), recorded.get("config"), recorded.get("kind"),
                recorded.get("identity", {}).get("id"), recorded.get("hostUUID")) != (node, config, kind, name, host_uuid):
            raise ValueError("Ownership proof belongs to another target")
        return
    observed = proof(json.load(sys.stdin), node, config, name, kind, host_uuid)
    if action == "check":
        if json.loads(owner.read_text()) != observed:
            raise ValueError("Resource identity/configuration no longer matches the ownership proof")
    elif action == "record":
        # Caller records only after successful declaration and actual observation.
        fd, temporary = tempfile.mkstemp(dir=owner.parent, prefix=".owner-")
        try:
            with os.fdopen(fd, "w") as output:
                json.dump(observed, output, sort_keys=True)
            os.replace(temporary, owner)
        finally:
            if os.path.exists(temporary):
                os.unlink(temporary)
    else:
        raise ValueError("Unknown ownership action")


if __name__ == "__main__":
    try:
        main()
    except (KeyError, ValueError, OSError, TypeError) as error:
        raise SystemExit(f"Ownership refused: {error}") from error
