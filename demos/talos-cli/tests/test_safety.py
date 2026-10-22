"""Executable negative-path checks. These do not claim live Talos coverage."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class SafetyTests(unittest.TestCase):
    def run_script(self, relative, **extra):
        env = os.environ.copy()
        env.pop("NODE", None)
        env.pop("TALOSCONFIG", None)
        env.update(extra)
        return subprocess.run(["bash", str(ROOT / relative)], env=env,
                              capture_output=True, text=True, timeout=15)

    def test_native_demo_requires_explicit_node(self):
        result = self.run_script("demos/04-native-vm/pre-demo.sh")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("NODE", result.stderr)

    def test_cleanup_refuses_unowned_state(self):
        with tempfile.TemporaryDirectory() as state:
            result = self.run_script("scripts/teardown.sh", LAB_ROOT=state)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("ownership", result.stderr)

    def test_setup_refuses_partial_state(self):
        with tempfile.TemporaryDirectory() as state:
            Path(state, "owner").write_text("talos-cli-demo-v1:docker:talos-cli-demo-docker\n")
            result = self.run_script("scripts/setup.sh", LAB_ROOT=state, PROVIDER="docker")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("incomplete", result.stderr)

    def test_released_client_cannot_run_native_vm_preview(self):
        client = Path(os.environ.get("TALOSCTL", ROOT / ".state/tools/talosctl"))
        self.assertTrue(client.exists(), "Run make tools before safety tests")
        with tempfile.TemporaryDirectory() as scratch:
            iso = Path(scratch, "never-uploaded.iso")
            iso.write_bytes(b"negative-path fixture; never uploaded")
            result = self.run_script("demos/04-native-vm/pre-demo.sh",
                                     NODE="192.0.2.1", TALOSCONFIG="/does/not/exist",
                                     TALOSCTL=str(client), ISO=str(iso), ALLOW_NATIVE_PATCH="1")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("no native hypervisor", result.stderr)

    def test_instance_status_matches_only_running_heartbeat(self):
        import json
        fixture = {"spec": {"containerID": "heartbeat", "phase": "running", "pid": 42}}
        result = subprocess.run(["python3", str(ROOT / "scripts/container-status.py"), "running"],
                                input=json.dumps(fixture), capture_output=True, text=True)
        self.assertEqual(result.returncode, 0)
        fixture["spec"]["containerID"] = "not-our-container"
        result = subprocess.run(["python3", str(ROOT / "scripts/container-status.py"), "running"],
                                input=json.dumps(fixture), capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)

    def test_demo_magic_preserves_command_failure(self):
        result = subprocess.run(
            ["bash", "-c", 'set -euo pipefail; source "$1"; demo "false"; printf "UNREACHABLE\\n"',
             "bash", str(ROOT / "scripts/common.sh")],
            capture_output=True, text=True, timeout=15)
        self.assertIn("false", result.stdout)
        self.assertNotIn("No such file", result.stderr)
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertNotIn("UNREACHABLE", result.stdout)


if __name__ == "__main__":
    unittest.main()
