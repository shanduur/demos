"""Synthetic ownership fixtures only: no native API/runtime coverage is implied."""
import copy
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT_ROOT = Path(os.environ.get("COUNTERFACTUAL_SCRIPT_ROOT", ROOT))
HOST_UUID = "11111111-1111-4111-8111-111111111111"
module = importlib.util.spec_from_file_location("ownership", ROOT / "scripts/native-ownership.py")
assert module is not None and module.loader is not None
ownership = importlib.util.module_from_spec(module)
module.loader.exec_module(ownership)


def resource(name="talos-iso-demo"):
    return {"metadata": {"id": name, "namespace": "hypervisor", "type": "VirtualMachineSpecs.hypervisor.talos.dev", "created": "2026-10-08T12:00:00Z"}, "spec": {"powerState": "running", "cpu": {"cores": 2}}}


class OwnershipTests(unittest.TestCase):
    def test_host_uuid_is_parsed_and_placeholders_are_rejected(self):
        self.assertEqual(ownership.host_identity({"spec": {"uuid": HOST_UUID}}), HOST_UUID)
        for value in ("", "00000000-0000-0000-0000-000000000000", "ffffffff-ffff-ffff-ffff-ffffffffffff"):
            with self.assertRaises(ValueError):
                ownership.host_identity({"spec": {"uuid": value}})

    def test_empty_hardware_resource_stream_is_rejected(self):
        result = subprocess.run([sys.executable, str(ROOT / "scripts/native-ownership.py"), "host"], input="", text=True, capture_output=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("No SystemInformation UUID", result.stderr)

    def test_same_path_and_node_cannot_authorize_a_different_host(self):
        with tempfile.TemporaryDirectory() as parent:
            root = Path(parent) / "demos/talos-cli"
            state, env = self.fixture(root)
            observed = resource()
            (root / "resource.json").write_text(json.dumps(observed))
            (state / "owner").write_text(json.dumps(ownership.proof(observed, env["NODE"], env["TALOSCONFIG"], "talos-iso-demo", "vm", HOST_UUID)))
            env["HOST_UUID"] = "22222222-2222-4222-8222-222222222222"
            result = self.run_script(root, "cleanup.sh", env)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Ownership proof belongs to another target", result.stderr)
            self.assertFalse((root / "mutations").exists())
            self.assertEqual(json.loads((root / "resource.json").read_text()), observed)

    def test_recreated_or_modified_vm_does_not_match(self):
        original = resource()
        expected = ownership.proof(original, "node", "config", "talos-iso-demo", "vm", HOST_UUID)
        changed = copy.deepcopy(original)
        changed["metadata"]["created"] = "2026-10-08T13:00:00Z"
        self.assertNotEqual(expected, ownership.proof(changed, "node", "config", "talos-iso-demo", "vm", HOST_UUID))
        changed = copy.deepcopy(original)
        changed["spec"]["cpu"]["cores"] = 4
        self.assertNotEqual(expected, ownership.proof(changed, "node", "config", "talos-iso-demo", "vm", HOST_UUID))
        self.assertNotEqual(expected, ownership.proof(original, "other-node", "config", "talos-iso-demo", "vm", HOST_UUID))

    def test_library_upload_keeps_identity_but_backing_change_does_not(self):
        library = resource("talos-demo-images")
        library["metadata"]["type"] = "ContentLibraryStatuses.hypervisor.talos.dev"
        library["spec"] = {"ready": True, "volumeID": "u-vm-images", "path": "/var/mnt/vm-images", "fingerprint": "before"}
        expected = ownership.proof(library, "node", "config", "talos-demo-images", "library", HOST_UUID)
        library["spec"]["fingerprint"] = "after-upload"
        self.assertEqual(expected, ownership.proof(library, "node", "config", "talos-demo-images", "library", HOST_UUID))
        library["spec"]["volumeID"] = "unrelated-volume"
        self.assertNotEqual(expected, ownership.proof(library, "node", "config", "talos-demo-images", "library", HOST_UUID))

    def test_unobserved_identity_is_rejected(self):
        missing = resource()
        del missing["metadata"]["created"]
        with self.assertRaises(KeyError):
            ownership.proof(missing, "node", "config", "talos-iso-demo", "vm", HOST_UUID)

    def fixture(self, root):
        # Copy only the code exercised; all client responses below are explicit mocks.
        for relative in ("scripts/common.sh", "scripts/resource-absent.py", "demos/04-native-vm/cleanup.sh", "demos/04-native-vm/demo.sh", "demos/04-native-vm/stop-vm.yaml", "demos/04-native-vm/delete-vm.yaml", "demos/04-native-vm/library.yaml"):
            target = root / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(SCRIPT_ROOT / relative, target)
        helper = Path(os.environ.get("COUNTERFACTUAL_OWNERSHIP_HELPER", ROOT / "scripts/native-ownership.py"))
        shutil.copy2(helper, root / "scripts/native-ownership.py")
        # Reproduce demos/<name>/ and lib/ so common.sh loads the real helper.
        helper_dir = root.parents[1] / "lib"
        helper_dir.mkdir(exist_ok=True)
        shutil.copy2(ROOT.parents[1] / "lib/demo-magic.sh", helper_dir / "demo-magic.sh")
        state = root / ".state/native-vm"
        state.mkdir(parents=True)
        (state / "selected-host-uuid").write_text(HOST_UUID)
        (state / "vm.yaml").write_text("digest: 'sha256:" + "0" * 64 + "'\n")
        (root / "demos/04-native-vm/pre-demo.sh").write_text("#!/usr/bin/env bash\nexit 0\n")
        client = root / "mock-talosctl"
        client.write_text("#!" + sys.executable + '''
import json, os
from pathlib import Path
import sys
root = Path(os.environ['FIXTURE'])
args = sys.argv[1:]
state = root / 'resource.json'
if 'get' in args:
    if args[args.index('get') + 1] == 'systeminformation':
        print(json.dumps({'spec': {'uuid': os.environ['HOST_UUID']}}))
        raise SystemExit(0)
    current = json.loads(state.read_text())
    if current is not None:
        print(json.dumps(current))
elif 'patch' in args:
    if os.environ.get('FAIL_PATCH') == '1':
        raise SystemExit(7)
    if '--dry-run' not in args:
        with (root / 'mutations').open('a') as log:
            log.write(' '.join(args) + '\\n')
        if any(a.endswith('delete-vm.yaml') for a in args):
            state.write_text('null')
        elif any(a.endswith('stop-vm.yaml') for a in args):
            current = json.loads(state.read_text())
            current['spec']['powerState'] = 'stopped'
            state.write_text(json.dumps(current))
''')
        client.chmod(0o755)
        env = dict(os.environ, TALOSCTL=str(client), NODE="fixture-node", TALOSCONFIG="fixture-config", ISO="fixture.iso", ALLOW_NATIVE_PATCH="1", FIXTURE=str(root), HOST_UUID=HOST_UUID)
        env.pop("DEMO_TYPING_SPEED", None)
        return state, env

    def run_script(self, root, name, env):
        return subprocess.run(["bash", str(root / "demos/04-native-vm" / name)], env=env, text=True, capture_output=True, timeout=10)

    def test_failed_before_creation_has_no_cleanup_authority(self):
        with tempfile.TemporaryDirectory() as parent:
            root = Path(parent) / "demos/talos-cli"
            state, env = self.fixture(root)
            env["FAIL_PATCH"] = "1"
            result = self.run_script(root, "demo.sh", env)
            self.assertEqual(result.returncode, 7, result.stderr)
            self.assertFalse((state / "owner").exists(), "A failed-before-create run authorized cleanup")

    def test_cleanup_consumes_proof_and_refuses_later_name_reuse(self):
        with tempfile.TemporaryDirectory() as parent:
            root = Path(parent) / "demos/talos-cli"
            state, env = self.fixture(root)
            observed = resource()
            (root / "resource.json").write_text(json.dumps(observed))
            (state / "owner").write_text(json.dumps(ownership.proof(observed, env["NODE"], env["TALOSCONFIG"], "talos-iso-demo", "vm", HOST_UUID)))
            result = self.run_script(root, "cleanup.sh", env)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse((state / "owner").exists())
            self.assertEqual(json.loads((root / "resource.json").read_text()), None)
            mutations = (root / "mutations").read_text()
            recreated = resource()
            recreated["metadata"]["created"] = "2026-10-08T13:00:00Z"
            (root / "resource.json").write_text(json.dumps(recreated))
            repeated = self.run_script(root, "cleanup.sh", env)
            self.assertNotEqual(repeated.returncode, 0)
            self.assertEqual((root / "mutations").read_text(), mutations)
            self.assertEqual(json.loads((root / "resource.json").read_text()), recreated)

    def test_cleanup_refuses_reused_resource_identity_before_mutation(self):
        with tempfile.TemporaryDirectory() as parent:
            root = Path(parent) / "demos/talos-cli"
            state, env = self.fixture(root)
            original = resource()
            recreated = copy.deepcopy(original)
            recreated["metadata"]["created"] = "2026-10-08T13:00:00Z"
            (root / "resource.json").write_text(json.dumps(recreated))
            (state / "owner").write_text(json.dumps(ownership.proof(original, env["NODE"], env["TALOSCONFIG"], "talos-iso-demo", "vm", HOST_UUID)))
            result = self.run_script(root, "cleanup.sh", env)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Ownership refused", result.stderr)
            self.assertFalse((root / "mutations").exists())
            self.assertEqual(json.loads((root / "resource.json").read_text()), recreated)

    def test_already_absent_cleanup_consumes_proof_without_mutation(self):
        with tempfile.TemporaryDirectory() as parent:
            root = Path(parent) / "demos/talos-cli"
            state, env = self.fixture(root)
            (root / "resource.json").write_text("null")
            (state / "owner").write_text(json.dumps(ownership.proof(resource(), env["NODE"], env["TALOSCONFIG"], "talos-iso-demo", "vm", HOST_UUID)))
            result = self.run_script(root, "cleanup.sh", env)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse((state / "owner").exists())
            self.assertFalse((root / "mutations").exists())


if __name__ == "__main__":
    unittest.main()
