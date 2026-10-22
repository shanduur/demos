"""Incident entrypoints refuse unowned state before touching a live cluster."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
DEMO = ROOT / "demos/06-no-ssh-incident"


class IncidentSafetyTests(unittest.TestCase):
    def setUp(self):
        # Only the version prerequisite is stubbed. These tests exercise guards,
        # not Talos RPCs; live rehearsals verify the real client/server path.
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.client = Path(temp.name, "talosctl")
        self.client.write_text("#!/bin/sh\nprintf 'Tag: v1.14.2\\n'\n")
        self.client.chmod(0o755)

    def run_script(self, name, state, provider="docker"):
        env = os.environ.copy()
        env.update(LAB_ROOT=state, PROVIDER=provider, TALOSCTL=str(self.client))
        return subprocess.run(["bash", str(DEMO / name)], env=env,
                              capture_output=True, text=True, timeout=15)

    def test_all_entrypoints_refuse_unowned_state(self):
        with tempfile.TemporaryDirectory() as state:
            for name in ["pre-demo.sh", "demo.sh", "cleanup.sh"]:
                with self.subTest(script=name):
                    result = self.run_script(name, state)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn("ownership", result.stderr)

    def test_all_entrypoints_refuse_non_docker_provider(self):
        with tempfile.TemporaryDirectory() as state:
            for name in ["pre-demo.sh", "demo.sh", "cleanup.sh"]:
                with self.subTest(script=name):
                    result = self.run_script(name, state, "qemu")
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn("disposable Docker lab", result.stderr)

    def test_empty_control_plane_label_is_rejected(self):
        import json
        with tempfile.TemporaryDirectory() as state:
            for name, value in {
                "owner": "talos-cli-demo-v1:docker:talos-cli-demo-docker\n",
                "ready": "test fixture\n",
                "talosconfig": "# unused test fixture\n", "kubeconfig": "# unused test fixture\n",
                "node": "10.79.0.3\n", "endpoint": "10.79.0.2\n",
            }.items():
                Path(state, name).write_text(value)
            for labels in [{}, {"node-role.kubernetes.io/control-plane": ""},
                           {"node-role.kubernetes.io/master": ""}]:
                with self.subTest(labels=labels):
                    node = {"metadata": {"name": "talos-cli-demo-docker-worker-1", "labels": labels},
                            "status": {"addresses": [{"type": "InternalIP", "address": "10.79.0.3"}]}}
                    env = os.environ.copy()
                    env.update(LAB_ROOT=state, PROVIDER="docker", NODE_JSON=json.dumps(node), TALOSCTL=str(self.client))
                    script = 'source "$1"; k() { printf "%s" "$NODE_JSON"; }; docker() { printf "10.79.0.3\\n"; }; assert_worker'
                    result = subprocess.run(["bash", "-c", script, "bash", str(DEMO / "common.sh")],
                                            env=env, capture_output=True, text=True, timeout=15)
                    self.assertEqual(result.returncode == 0, not labels, result.stderr)
                    if labels:
                        self.assertIn("Refusing target", result.stderr)

    def test_entrypoints_refuse_partial_owned_state(self):
        with tempfile.TemporaryDirectory() as state:
            Path(state, "owner").write_text("talos-cli-demo-v1:docker:talos-cli-demo-docker\n")
            for name in ["pre-demo.sh", "demo.sh", "cleanup.sh"]:
                with self.subTest(script=name):
                    result = self.run_script(name, state)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn("setup.sh first", result.stderr)


if __name__ == "__main__":
    unittest.main()
