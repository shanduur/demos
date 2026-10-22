"""Fail if the requested ID exists in actual talosctl JSON resources."""
import json
import sys

text = sys.stdin.read().strip()
decoder = json.JSONDecoder()
while text:
    resource, end = decoder.raw_decode(text)
    if resource.get("metadata", {}).get("id") == sys.argv[1]:
        raise SystemExit(1)
    text = text[end:].lstrip()
