# Talos CLI cheat sheet

Containers, local Talos VMs, and native guest VMs. Focus on Talos 1.13 and 1.14.

Checked 2026-10-08 against official `talosctl` v1.13.11 and v1.14.2 binaries, tagged source, and release notes. Commands below use v1.14.2 unless marked otherwise. This is an operator reference, not a production installation guide.

## 1. Know which layer you are managing

| Task | Tool or configuration | Version boundary |
| --- | --- | --- |
| Inspect Kubernetes containers on a Talos node | `talosctl containers`, `logs`, `stats` | 1.13 uses `--kubernetes`; 1.14 uses `--namespace cri` |
| Create, scale, or exec into Kubernetes workloads | `kubectl` | Talos CLI is not a replacement for Kubernetes workload management |
| Run a standalone container without Kubernetes scheduling | `ContainerConfig` | Added in 1.14 |
| Open a privileged troubleshooting container | `talosctl debug` | Added in 1.13 |
| Run Talos itself inside Docker | `talosctl cluster create docker` | Local development cluster |
| Run Talos itself inside QEMU VMs | `talosctl cluster create qemu` | Local development cluster |
| Run a guest VM on a Talos host through the native API | `VirtualMachineConfig`, `talosctl hypervisor` | Development-only here; absent from released v1.14.2 |

Talos does not provide a normal host SSH shell. Use its API for node administration. `talosctl debug` is a privileged escape hatch for troubleshooting, not a persistent host configuration mechanism.

## 2. Target a node explicitly

```bash
export TALOSCONFIG="$HOME/.talos/config"
export NODE=192.0.2.11
export ENDPOINT=192.0.2.10

# Endpoint = API connection point. Node = machine that receives the request.
talosctl --endpoints "$ENDPOINT" --nodes "$NODE" version

# Optional: persist defaults in the active client context.
talosctl config info
talosctl config endpoints "$ENDPOINT"
talosctl config nodes "$NODE"

# Client version only; no node connection needed.
talosctl version --client
```

The example IPs are documentation placeholders. Use your actual addresses. Configuration commands change the active client context; explicit flags avoid accidental targeting. The remaining examples assume the correct endpoints are already configured.

## 3. First-pass diagnostics

```bash
talosctl -n "$NODE" dashboard
talosctl -n "$NODE" health
talosctl -n "$NODE" service
talosctl -n "$NODE" events
talosctl -n "$NODE" dmesg
talosctl -n "$NODE" logs machined --tail 100
talosctl -n "$NODE" logs containerd --tail 100
talosctl -n "$NODE" logs cri --tail 100
talosctl -n "$NODE" logs kubelet --tail 100

# Discover available resource types before guessing names.
talosctl -n "$NODE" get rd
talosctl -n "$NODE" get machinestatus -o yaml
talosctl -n "$NODE" get links
talosctl -n "$NODE" get addresses
talosctl -n "$NODE" get routes
talosctl -n "$NODE" get disks
talosctl -n "$NODE" get volumestatus -o yaml
```

For an isolated 1.14 workload plane, also inspect `talosctl -n "$NODE" logs sandboxd`. A failure of `sandboxd` can restart CRI, kubelet, and pods without rebooting the node.

## 4. Container namespaces

These are Talos CLI runtime selectors, **not Kubernetes namespaces** such as `default` or `kube-system`.

| Selector | What it addresses | Main commands |
| --- | --- | --- |
| `system` | Talos service containers | `containers`, `logs`, `stats`, `restart` default here |
| `cri` | Kubernetes workloads | Select explicitly for node-side pod diagnostics |
| `taloscontainers` | Standalone `ContainerConfig` containers | Available in 1.14 |
| `inmem` | In-memory runtime for debug/image operations | `debug` defaults here |

`image` defaults to `cri`, unlike `containers` and `logs`, which default to `system`. Always select the namespace in image recipes.

### Inspect Kubernetes workloads from the node

```bash
# Talos 1.14
talosctl -n "$NODE" containers --namespace cri
talosctl -n "$NODE" stats --namespace cri

# Copy the actual ID/name from the container listing.
export CONTAINER_ID='<container-id>'
talosctl -n "$NODE" logs --namespace cri "$CONTAINER_ID" --tail 100
talosctl -n "$NODE" logs --namespace cri "$CONTAINER_ID" --follow
```

For 1.13, use `containers --kubernetes`, `stats --kubernetes`, and `logs --kubernetes "$CONTAINER_ID"`. The 1.14 release notes deprecate the old flag; the tested v1.14.2 help exposes `--namespace` instead. Do not rely on old `-k` recipes.

Use `kubectl logs`, `kubectl exec`, or `kubectl rollout restart` for normal application operations. A node-side container restart is not a Kubernetes deployment rollout.

### Manage images

```bash
talosctl -n "$NODE" image list --namespace cri
talosctl -n "$NODE" image pull --namespace cri docker.io/library/busybox:1.37.0

# Only remove an image you intentionally no longer need.
talosctl -n "$NODE" image remove --namespace cri docker.io/library/busybox:1.37.0

# Standalone container image inventory, 1.14.
talosctl -n "$NODE" image list --namespace taloscontainers
```

Pulling an image does not start a container. Removing an image reference is not proof that every cached blob disappeared. The 1.13 image API added import support, but the tested v1.14.2 CLI has **no `image import` subcommand**. For a local debug archive, use `talosctl debug ./debug-tools.tar --args /bin/sh`.

## 5. Standalone containers, 1.14

`ContainerConfig` declares a node-local container without a Kubernetes Pod or Deployment. Apply the document through machine configuration. Talos starts it without rebuilding the OS image or rebooting, and restarts it five seconds after it stops.

Save this as `container.yaml`:

```yaml
apiVersion: v1alpha1
kind: ContainerConfig
name: heartbeat
image: docker.io/library/busybox:1.37.0
entrypoint:
  - /bin/sh
args:
  - -c
  - 'while true; do date; sleep 30; done'
runAs:
  uid: 65534
  gid: 65534
security:
  profile: restricted
network:
  mode: none
resources:
  limits:
    cpu: 100m
    memory: 32MiB
```

The tag keeps the example readable. For reproducible deployments, replace it with a verified `repository@sha256:<digest>` reference. The validator warns about an unpinned image.

```bash
# Preview first. Confirm the diff touches only the intended document.
talosctl -n "$NODE" patch machineconfig --patch-file container.yaml --dry-run

# Apply only after checking the preview.
talosctl -n "$NODE" patch machineconfig --patch-file container.yaml

# Follow reconciliation and runtime output.
talosctl -n "$NODE" get containerlifecycle -o yaml
talosctl -n "$NODE" get containerimagestatus -o yaml
talosctl -n "$NODE" get containerinstancestatus -o yaml
talosctl -n "$NODE" get containermountstatus -o yaml
talosctl -n "$NODE" containers --namespace taloscontainers
talosctl -n "$NODE" logs --namespace taloscontainers heartbeat --follow
talosctl -n "$NODE" stats --namespace taloscontainers

# Interrupts this container; Talos reconciles it back to running.
talosctl -n "$NODE" restart --namespace taloscontainers heartbeat
```

These containers are not Talos services. Inspect `ContainerLifecycle` and `ContainerInstanceStatus`, not `talosctl service heartbeat`. The tagged configuration reference calls this `ContainerStatus`, but the tagged resource definitions expose the lifecycle and instance status types used above.

### Networking, mounts, and security

- `network.mode: none` creates an empty network namespace. `host` shares the host's network namespace; there is no Docker-style port mapping in this document.
- `security.profile: restricted` drops capabilities and device access and makes the root filesystem and sysfs read-only. Use typed writable mounts where the application needs them.
- `privileged` grants broad host access. Avoid it for ordinary applications.
- There are no user namespaces. UID 0 is host UID 0, even though other isolation controls still apply.
- `mounts[].userVolume` refers to a `UserVolumeConfig` by name and makes startup wait for that volume. It mounts from `/var/mnt/<name>`.
- `mounts[].tmpfs` is scratch space, not durable storage.
- `mounts[].hostPath` needs an existing source path; Talos will not create it.
- Environment values are stored verbatim in machine configuration. Treat that configuration as sensitive.
- `security.machinedAccess` exposes the Talos API socket. Do not enable it for untrusted workloads.
- `dependsOn` can gate startup on paths, networking, clock synchronization, or other containers. A missing condition can leave a container waiting indefinitely.

### Remove the declaration

Save as `delete-container.yaml`:

```yaml
apiVersion: v1alpha1
kind: ContainerConfig
name: heartbeat
$patch: delete
```

```bash
talosctl -n "$NODE" patch machineconfig --patch-file delete-container.yaml --dry-run
talosctl -n "$NODE" patch machineconfig --patch-file delete-container.yaml
talosctl -n "$NODE" get containerlifecycle -o yaml
talosctl -n "$NODE" containers --namespace taloscontainers
```

This removes the declaration. It is not a request to wipe a separately provisioned user volume.

## 6. Privileged debug container, 1.13+

```bash
# Interactive terminal required. This grants privileged node access.
talosctl -n "$NODE" debug docker.io/library/alpine:3.22 --args /bin/sh

# Or load tools from a local image archive.
talosctl -n "$NODE" debug ./debug-tools.tar --args /bin/sh
```

Use a trusted, preferably digest-pinned image. `debug` defaults to `inmem`; the tagged implementation also accepts `system` and `cri`, and rejects `taloscontainers`. The v1.14.2 help omits `cri`, so the implementation and its tests are the evidence for that selector. Do not treat the debug shell as SSH, or changes made there as declarative persistent configuration.

## 7. Local Talos clusters in Docker or QEMU

These commands create **Talos nodes**, not guest VMs hosted by an existing Talos node.

The tested 1.13.11 and 1.14.2 binaries use `cluster create docker` and `cluster create qemu`. Older recipes using provider flags on `cluster create` do not match these binaries. Always check your exact binary's help.

### Talos inside Docker

Requires a working Docker daemon. Use a unique disposable cluster name and a private state directory.

Successful Docker/QEMU creation merges and activates a context in the selected kubeconfig. Without an explicit `KUBECONFIG` this mutates the default file; downloading another kubeconfig afterward does not undo it. The tested user-facing create commands have no `--skip-kubeconfig` flag. The examples below select private files **before** creation. QEMU passes that selection through `sudo env` so root's default kubeconfig is not used.

```bash
umask 077
export LAB="$PWD/.talos-cli-lab"
mkdir -p "$LAB"
export KUBECONFIG="$LAB/docker-kubeconfig"

talosctl cluster create docker \
  --name cheatsheet-docker \
  --state "$LAB/clusters" \
  --image ghcr.io/siderolabs/talos:v1.14.2 \
  --subnet 10.77.0.0/24 \
  --workers 1 \
  --talosconfig-destination "$LAB/docker-talosconfig"

talosctl cluster show --name cheatsheet-docker --state "$LAB/clusters"
TALOSCONFIG="$LAB/docker-talosconfig" talosctl --nodes 10.77.0.2 version
kubectl get nodes
```

The Docker provider shares the host kernel. Do not use it as proof of Talos kernel, disk installation, boot, or hardware virtualization behavior.

### Talos inside QEMU VMs

On Linux, prepare QEMU and host virtualization/networking prerequisites. The local provisioner needs root for its host network setup. Choose an unused CIDR; do not recreate an existing cluster to run this example.

```bash
umask 077
export LAB="$PWD/.talos-cli-lab"
mkdir -p "$LAB"
export TALOSCTL="$(command -v talosctl)"
export KUBECONFIG="$LAB/qemu-kubeconfig"

sudo env KUBECONFIG="$KUBECONFIG" "$TALOSCTL" cluster create qemu \
  --name cheatsheet-qemu \
  --state "$LAB/clusters" \
  --presets iso \
  --talos-version v1.14.2 \
  --cidr 10.78.0.0/24 \
  --controlplanes 1 \
  --workers 1 \
  --memory-controlplanes 2GiB \
  --memory-workers 2GiB \
  --disks virtio:20GiB,virtio:10GiB \
  --talosconfig-destination "$LAB/qemu-talosconfig" && \
  sudo chown "$(id -u):$(id -g)" "$LAB/qemu-talosconfig" "$KUBECONFIG" && \
  chmod 600 "$LAB/qemu-talosconfig" "$KUBECONFIG"

sudo "$TALOSCTL" cluster show --provisioner qemu --name cheatsheet-qemu --state "$LAB/clusters"
TALOSCONFIG="$LAB/qemu-talosconfig" talosctl --nodes 10.78.0.2 version
kubectl get nodes
```

`iso`, `iso-secureboot`, `pxe`, and `disk-image` are boot presets. Select exactly one of those. The `maintenance` preset can additionally skip machine-config application. Extra disks after the first are added only to worker VMs.

For a 1.13.11 lab, use the matching client and `--talos-version v1.13.11`; for Docker, change the image tag instead. Do not apply a 1.14 `ContainerConfig` patch to a 1.13 node.

### Destroy only the named disposable lab

**Destructive: removes the lab and its VM/container state.** Use the same state path and privilege boundary as creation.

```bash
# Run only for the lab you intend to delete.
export LAB="$PWD/.talos-cli-lab"
export TALOSCTL="$(command -v talosctl)"
talosctl cluster destroy --name cheatsheet-docker --state "$LAB/clusters"
sudo "$TALOSCTL" cluster destroy --name cheatsheet-qemu --state "$LAB/clusters"
```

Keep downloaded talosconfig/kubeconfig files until teardown succeeds. Protect them as credentials; do not commit the lab directory.

## 8. Native guest VMs on a Talos host

**Not a released 1.13/1.14 recipe.** The official v1.14.2 binary returns `unknown command "hypervisor"`. Its tagged source does not contain `VirtualMachineConfig`. Do not confuse QEMU local-cluster creation, installing Talos on a hypervisor, or libvirt extensions with the development native VM API.

The following preview is source-checked against upstream commit `4e2e4f3080263005f23a0b350f20e291607f0be8`, in the v1.15 documentation tree. It is not a promise about the final 1.15 release. Use a matching development client/server and check their help before applying anything.

### Development-only content library and live ISO guest

Prerequisites: a Talos host with working hardware virtualization, the `libvirtd` system extension, and an existing writable mounted filesystem-backed volume named `vm-images`. If Talos itself is a VM, the outer hypervisor must expose nested virtualization. The library document below does not provision its backing volume.

Save as `library.yaml`:

```yaml
apiVersion: v1alpha1
kind: ContentLibraryConfig
name: images
backing:
  volume: vm-images
```

```bash
# Development client only. Confirm capability and existing node state first.
talosctl -n "$NODE" version
talosctl hypervisor --help
talosctl hypervisor content-library upload --help
talosctl hypervisor console --help

talosctl -n "$NODE" patch machineconfig --patch-file library.yaml --dry-run
talosctl -n "$NODE" patch machineconfig --patch-file library.yaml
talosctl -n "$NODE" get contentlibrarystatus -o yaml

# Supply a real, trusted guest ISO. Check the publisher's checksum as well.
export ISO="$PWD/guest.iso"
export DIGEST="sha256:$(sha256sum "$ISO" | cut -d ' ' -f 1)"
talosctl -n "$NODE" hypervisor content-library upload images "$ISO" \
  --name guest.iso --digest "$DIGEST"
talosctl -n "$NODE" hypervisor content-library list images
```

Save as `vm.yaml`. Replace the digest with the actual value printed by `printf '%s\n' "$DIGEST"`; shell variables do not expand inside a YAML file.

```yaml
apiVersion: v1alpha1
kind: VirtualMachineConfig
name: iso-demo
powerState: running
cpu:
  count: 1
memory:
  size: 512MiB
firmware:
  type: bios
disks:
  - name: install
    type: cdrom
    bootOrder: 1
    provision:
      fromImage:
        library: images
        file: guest.iso
        digest: sha256:<actual-iso-digest>
console:
  serial:
    enabled: true
```

This intentionally has no network interface or writable guest disk. Choose an ISO that supports BIOS boot and a serial console. For networking, add an interface under `networking.interfaces` using a real existing host Ethernet link or alias and a unique MAC address. For a persistent installation, declare a `StoragePool` backed by another writable filesystem volume, reference that pool from a writable VM disk, and install onto it. An ISO boot alone is not persistent. The [pinned StoragePool reference](https://github.com/siderolabs/talos/blob/4e2e4f3080263005f23a0b350f20e291607f0be8/website/content/v1.15/reference/configuration/storage/storagepool.md) gives its configuration shape and `libvirtd` prerequisite.

```bash
talosctl -n "$NODE" patch machineconfig --patch-file vm.yaml --dry-run
talosctl -n "$NODE" patch machineconfig --patch-file vm.yaml

talosctl -n "$NODE" get virtualmachinestatus -o yaml
talosctl -n "$NODE" get virtualmachinediskstatus -o yaml
talosctl -n "$NODE" get virtualmachinedomainstatus -o yaml

# Unix terminal, one node, Admin access.
talosctl -n "$NODE" hypervisor console iso-demo
```

Wait for ready disks and a running domain before attaching. The console does not replay previous output; press Enter if the screen is empty. Detach with **Ctrl-]**. Ctrl-C is forwarded to the guest, not used to detach.

To stop this VM, patch the same named `VirtualMachineConfig` with `powerState: stopped`. That is separate from deleting its declaration or wiping storage. Removing a disk detaches it; its storage-pool volume remains until deleted separately. A linked qcow2 disk depends on its content-library backing image for the disk's lifetime.

Development source references:

- [VirtualMachineConfig](https://github.com/siderolabs/talos/blob/4e2e4f3080263005f23a0b350f20e291607f0be8/website/content/v1.15/reference/configuration/hypervisor/virtualmachineconfig.md)
- [ContentLibraryConfig](https://github.com/siderolabs/talos/blob/4e2e4f3080263005f23a0b350f20e291607f0be8/website/content/v1.15/reference/configuration/hypervisor/contentlibraryconfig.md)
- [Content-library CLI](https://github.com/siderolabs/talos/blob/4e2e4f3080263005f23a0b350f20e291607f0be8/cmd/talosctl/cmd/talos/hypervisor.go)
- [Serial-console CLI](https://github.com/siderolabs/talos/blob/4e2e4f3080263005f23a0b350f20e291607f0be8/cmd/talosctl/cmd/talos/hypervisor_console.go)

## 9. What changed in 1.13 and 1.14

### Talos 1.13

| Change | Operator consequence |
| --- | --- |
| `talosctl debug` | Run a trusted privileged debug image or local archive |
| New image-management APIs | Listing, pulling, removing, and API-level importing; pull progress notifications |
| `ImageVerificationConfig` | Machine-wide image verification rules. An unmatched image is pulled without verification, so selective rules are not default-deny enforcement |
| CDI enabled by default | Extensions can supply dynamic device specifications under `/run/cdi`; NVIDIA support moved toward CDI and GPU Operator workflows |
| `ExternalVolumeConfig` with virtiofs | Useful when Talos runs as a VM; not supported with SELinux enforcing |
| CPU hot-add udev rules | Talos guest support for hot-added CPUs; this is not a native guest-VM management API |
| `EnvironmentConfig` | Replaces deprecated `.machine.env`; removing a variable requires removing it from the document and restarting the node |
| `KubeSpanConfig`, routing rules, VRF | New declarative network configuration documents |
| Optional Flannel network policies | Explicitly enable the feature; synchronize bootstrap manifests when changing an existing cluster |

### Talos 1.14

| Change | Operator consequence |
| --- | --- |
| `ContainerConfig` | Run node-local standalone containers, with typed mounts, limits, and startup dependencies |
| Unified runtime namespace selectors | Use `--namespace cri`, `system`, or `taloscontainers` for container diagnostics |
| `sandboxd` workload isolation | New generated configurations enable isolation; upgrades without `SecurityProfileConfig` preserve the old behavior |
| CRI customization documents | `CRICustomizationConfig` and `CRIBaseRuntimeSpecConfig` regenerate configuration and restart CRI without a node reboot; plan for workload disruption |
| NRI available by default | No machine patch needed merely to enable CRI NRI |
| Image Factory installer default | `ghcr.io/siderolabs/installer` is no longer published with releases; retain the Factory image matching your schematic/extensions |
| Apply mode change | `--mode=reboot` removed; use supported apply modes and a separate deliberate reboot when required |
| Filesystem trim | New generated configs include weekly trimming; upgraded configs do not enable it automatically. Encrypted volumes also need `allowDiscards` |
| Dedicated system volumes | ETCD, CRI, KUBELET, and LOG can use separate partitions; directory/partition choice is fixed at provisioning |
| LVM and software RAID | Declarative creation/growth and status resources; removal/wiping remains an explicit destructive operation |
| Native BGP, VethConfig, encrypted DNS, NTS | New node networking and secure DNS/time capabilities |
| Multi-document Kubernetes/kernel config | Prefer the new documents for new configurations; deprecated fields remain supported subject to documented conflicts |
| Encrypted support bundles | `talosctl support` encrypts for Sidero Labs by default; add your recipient or replace the recipient set when keeping bundles internally |
| etcd HTTP endpoint moved | Metrics/HTTP health move to port 2383 unless separately customized. Check scrapes and firewall rules; gRPC remains on 2379 |

### Two defaults that do not switch on merely by upgrading

```yaml
apiVersion: v1alpha1
kind: SecurityProfileConfig
workloadIsolation: true
---
apiVersion: v1alpha1
kind: FilesystemTrimConfig
interval: 168h0m0s
```

Add these deliberately to an upgraded cluster after reviewing storage/driver compatibility. With workload isolation, the deprecated in-tree iSCSI volume plugin cannot reach host `iscsid`; use CSI instead. Trim can reveal allocation patterns on encrypted storage when discard passthrough is enabled.

## 10. Safe configuration and upgrade habits

```bash
# Read-only preview before a live patch.
talosctl -n "$NODE" patch machineconfig --patch-file change.yaml --dry-run

# Rollback window for compatible configuration changes.
talosctl -n "$NODE" patch machineconfig \
  --patch-file change.yaml --mode try --timeout 3m

# Validate a complete local machine configuration, not just a patch fragment.
talosctl validate --config worker.yaml --mode metal

# Offline patch and validation, with no live-node mutation.
talosctl machineconfig patch worker.yaml \
  --patch @container.yaml --output worker-with-container.yaml
talosctl validate --config worker-with-container.yaml --mode metal
```

For an OS upgrade, use `talosctl upgrade --help` and the **actual Image Factory installer reference for your schematic**. Upgrade one node at a time and follow the versioned upgrade guide. Do not substitute an empty schematic and silently lose required extensions.

Talos and Kubernetes upgrades are separate operations. `talosctl upgrade` changes Talos; `talosctl upgrade-k8s` changes Kubernetes.

On nodes with a dedicated ETCD volume, wiping only EPHEMERAL does not erase etcd data. Inspect volume layout before any reset or wipe. This cheat sheet intentionally does not provide a generic node-wipe command.

## Sources and verification scope

Primary release references:

- [Talos 1.13.0 release notes](https://github.com/siderolabs/talos/releases/tag/v1.13.0)
- [Talos 1.14.0 release notes](https://github.com/siderolabs/talos/releases/tag/v1.14.0)
- [Talos 1.13.11 artifacts](https://github.com/siderolabs/talos/releases/tag/v1.13.11)
- [Talos 1.14.2 artifacts](https://github.com/siderolabs/talos/releases/tag/v1.14.2)
- [Tagged 1.14 CLI reference](https://github.com/siderolabs/talos/blob/v1.14.2/website/content/v1.14/reference/cli.md)
- [Tagged ContainerConfig reference](https://github.com/siderolabs/talos/blob/v1.14.2/website/content/v1.14/reference/configuration/container/containerconfig.md)
- [Tagged container resource definitions](https://github.com/siderolabs/talos/tree/v1.14.2/pkg/machinery/resources/containers)

Verification performed for this sheet:

- Executed both official client binaries and inspected command help. Verified the v1.14.2 binary against its published SHA-256 checksum.
- Checked 59 command/help flag sets and shell syntax for all stable-section Bash blocks.
- Generated a fresh v1.14.2 worker configuration, merged the heartbeat `ContainerConfig`, and ran offline validation successfully. The deletion patch also removed the document and left a valid configuration.
- Checked the standalone container fields and resource aliases against tagged source.
- No live node, container, guest VM, local cluster, or destructive command was exercised for this document. CLI/schema checks are not deployment proof.
