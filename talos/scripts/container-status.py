"""Read actual talosctl JSON output; never manufacture status."""
import json
import sys

text = sys.stdin.read().strip()
decoder = json.JSONDecoder()
resources = []
while text:
    resource, end = decoder.raw_decode(text)
    resources.append(resource)
    text = text[end:].lstrip()
statuses = [resource.get("spec", {}) for resource in resources
            if resource.get("spec", {}).get("containerID") == "heartbeat"]
if sys.argv[1] == "running":
    success = any(status.get("phase") in ("running", 1) and status.get("pid", 0) > 0
                  for status in statuses)
elif sys.argv[1] == "absent":
    success = not statuses
else:
    raise SystemExit("Expected running or absent")
raise SystemExit(0 if success else 1)
