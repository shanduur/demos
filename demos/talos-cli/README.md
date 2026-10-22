# Talos CLI presentation and demos

Start in this directory. The [Slidev deck](presentation/slides.md) teaches CLI targeting,
container namespaces, local Docker/QEMU nodes, and changes in Talos 1.13/1.14.
The [full cheat sheet](cheat-sheet.md) contains the longer command reference.

## Run the presentation

Requires Node.js 22 and npm. Dependencies are pinned in `presentation/package-lock.json`.

```bash
cd demos/talos-cli
make slides-install
make slides                 # Local Slidev, keyboard navigation and presenter mode
make build                  # Static site in presentation/dist/
make export                 # PDF, requires Playwright Chromium
```

Install the matching Playwright browser for PDF export if it is not available:

```bash
cd presentation
npx playwright install chromium
```

For browser/PDF verification, export first, then run a local preview on the
verification port in a second terminal:

```bash
cd presentation
npx slidev slides.md --port 3035   # terminal one; local-only, no --remote
npm run verify                   # terminal two, after npm run export
```

The check asserts 28 PDF pages and checks every slide for horizontal/vertical overflow.

## Recreate the released demos

Requires Bash, Python 3, `curl`, Docker, and `kubectl`. Linux is the tested host.
Demo-magic is already checked into the repository. Scripts execute every displayed command,
stop on failure, and proceed automatically without typing or Enter. Set
`DEMO_TYPING_SPEED=40` with `pv` installed to animate commands.

```bash
cd demos/talos-cli
make tools                  # v1.14.2, checked against release sha256sum.txt
make offline                # No node/cluster needed; full offline validation
make lab                    # One controlplane and one worker in Docker
make kubernetes             # Kubernetes workload, logs and CRI inventory
make standalone             # Node-local ContainerConfig, resources and logs
make cleanup-standalone
make cleanup-kubernetes
make teardown
```

Use an existing exact-release binary with `make TALOSCTL=/absolute/path/to/talosctl ...`.
Each demo directory also has a separately runnable `pre-demo.sh` and `demo.sh`.
Run preparation before the live demo. Both live container demos share the owned lab.
Kubernetes apply reconciles the same named resources. The standalone demo removes its
previous heartbeat declaration before replay because strategic merge appends list fields.
Cleanup is explicit;
there is no EXIT trap that destroys a cluster during a presentation.

| Directory | What runs | Configuration files |
| --- | --- | --- |
| `demos/01-offline-config/` | Generate, patch, validate, delete a document offline | `security-profile.yaml`, `filesystem-trim.yaml` |
| `demos/02-kubernetes-containers/` | Deployment, rollout, logs, Talos CRI inventory | `workload.yaml` |
| `demos/03-standalone-container/` | Add, inspect and remove a node-local container | `container.yaml`, `delete-container.yaml` |
| `demos/05-qemu-hosted-nodes/` | Inspect released Talos node VMs, disks and mounts | No patch required |
| `demos/04-native-vm/` | Development-only library/upload/ISO guest lifecycle | `library.yaml`, `vm.yaml.template`, `stop-vm.yaml`, `delete-vm.yaml`, `volumes.yaml`, `storage-pool.yaml` |

Both BusyBox workloads pin the registry's multi-architecture image digest, not just its tag.
Credentials, downloaded tools, generated full machine configs and rendered VM YAML stay
under ignored `.state/`, with private access-file permissions. Do not publish that directory.

### QEMU-hosted Talos nodes

QEMU hosting is available in released Talos. It is different from native guest VM management.
Requires Linux, QEMU, sudo, suitable virtualization support, and disk space for four disks.
The lab uses `10.80.0.0/24`; Docker uses `10.79.0.0/24`. Check those subnets are unused first.

```bash
make qemu-lab
make qemu
make PROVIDER=qemu kubernetes
make PROVIDER=qemu standalone
make PROVIDER=qemu cleanup-standalone
make PROVIDER=qemu cleanup-kubernetes
make PROVIDER=qemu teardown
```

The exact 1.14.2 syntax is `cluster create qemu --presets iso`, not an older
`cluster create --provisioner` or `--kind` recipe. Inspect with
`cluster show --provisioner qemu --name talos-cli-demo-qemu --state "$PWD/.state/qemu/clusters"`.

### State and safety

Successful cluster creation normally merges into and activates the default kubeconfig.
These scripts set `KUBECONFIG` to the private lab file **before** creation, including across
sudo for QEMU. They pass a private talosconfig destination as well. A later kubeconfig
download alone would not undo the earlier default-file side effect.

Only `talos-cli-demo-docker` or `talos-cli-demo-qemu` with matching local ownership state
can be reused or destroyed. Incomplete setup fails closed. Inspect `.state/<provider>/`
then run the corresponding teardown before recreating. There is no generic reset/wipe,
no forced cluster destroy, and no lifecycle operation against an ambient context.

The standalone demo only targets the owned lab's worker. It does not adopt an arbitrary
external node. The offline isolation/trim documents are never applied automatically.
Review CSI/driver compatibility and encrypted-volume discard behavior before live use.

## Development-only native VM preview

**Not available in released Talos 1.13 or 1.14.** The schema and CLI examples follow upstream
commit [`4e2e4f3080263005f23a0b350f20e291607f0be8`](https://github.com/siderolabs/talos/tree/4e2e4f3080263005f23a0b350f20e291607f0be8).
Use matching client/server development builds with `hypervisor` support.

The host must expose a usable SMBIOS UUID that is unique to that host (not shared
by cloned machines). Hardware discovery is required; Docker-mode nodes without this
resource are deliberately rejected rather than falling back to an IP/config pathname.
It must already have the `libvirtd` system extension and a writable, mounted
filesystem volume named `vm-images`. `volumes.yaml` offers optional directory-volume
prerequisites; review capacity and apply them separately to an explicitly disposable host.
The preview does not provision partitions, install extensions, create or destroy the host cluster.

Choose a trusted BIOS-bootable ISO with serial-console support and verify its publisher's
checksum separately. The upload's computed SHA-256 detects transport/content changes;
it does not establish publisher authenticity. Reserve the names `talos-demo-images` and
`talos-iso-demo` exclusively for this demo. Do not point the script at an unrelated guest/library
using those names.

```bash
export TALOSCTL=/absolute/path/to/matching-development-talosctl
export TALOSCONFIG=/absolute/path/to/disposable-host-talosconfig
export NODE=192.0.2.10          # Replace with the actual existing development host
export ISO=/absolute/path/to/trusted-serial-console.iso
bash demos/04-native-vm/pre-demo.sh    # Capability/version/volume checks; renders YAML
ALLOW_NATIVE_PATCH=1 bash demos/04-native-vm/demo.sh
bash demos/04-native-vm/console.sh     # Explicit interactive step, detach with Ctrl-]
ALLOW_NATIVE_PATCH=1 bash demos/04-native-vm/cleanup.sh
```

Without a host, validate the preview documents using only the development client:

```bash
make native-schema TALOSCTL=/absolute/path/to/development-talosctl
```

This uses a content-free digest for schema checks only; it performs no upload or boot.
The normal native demo computes a real digest from your actual ISO instead.

The VM preview refuses to adopt an existing VM with the same name. Run its owned cleanup
before replaying it. Cleanup verifies the observed resource's creation identity and
configuration, bound to an observed usable SMBIOS host UUID plus node/config, then consumes that ownership proof after
verified removal. Preparation refuses an unrelated same-name library; a retained
owned library is reusable only with matching creation/backing identity. A run that
fails before observing creation has no cleanup authority. Ambiguous or externally
changed resources require manual inspection, not an automatic destructive retry.

The normal demo remains automatic. Console attachment is separate because it needs a real
terminal and guest input. Wait for ready disks and a running domain before attaching.
The console does not replay earlier output. Press Enter if it is blank.

The ISO guest intentionally has no network or writable disk. **Booting an ISO is not a
persistent OS installation.** `storage-pool.yaml` is an optional persistent-storage example,
not applied by the demo. Install to a writable VM disk and prove a disk-only restart before
claiming persistence. Stopping/deleting the VM does not wipe retained storage. Cleanup leaves
its library, uploaded ISO and backing volume intact.

## Verification

```bash
make check                  # ShellCheck, Bash syntax, safety tests, real offline validator
make build
```

The check target does not provision a live cluster. See [verification.md](verification.md)
for the actual executed gates and explicitly untested paths. Primary release references
and version boundaries are linked in the deck and full cheat sheet.
