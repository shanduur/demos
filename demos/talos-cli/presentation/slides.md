---
theme: default
colorSchema: dark
title: Talos CLI | Four ways to operate containers and VMs
info: |
  Operator workshop for Talos 1.13 and 1.14. Native guest VM material is development-only.
---

<div class="eyebrow">Talos operator workshop</div>

# Four layers. One CLI.

Containers, local Talos clusters, and a development-only guest VM API.

<div class="rule muted small">Commands shown against the vetted 1.14.2 reference unless labeled otherwise.</div>

---

# Decide what you are managing

<div class="diagram">
  <div><b>Kubernetes workload</b><span>kubectl owns desired state</span></div>
  <div><b>Talos node</b><span>talosctl inspects runtime and machine config</span></div>
  <div><b>Guest VM</b><span>native API exists only in pinned development source</span></div>
</div>

<p class="takeaway">Choose the owner before choosing the command.</p>

---

# Endpoint is not node

```bash
export NODE=192.0.2.11 ENDPOINT=192.0.2.10
talosctl --endpoints "$ENDPOINT" --nodes "$NODE" version
```

The endpoint receives the API connection. The node receives the request. These IPs are documentation placeholders.

---

# Start with read-only signals

```bash
talosctl -n "$NODE" health
talosctl -n "$NODE" service
talosctl -n "$NODE" events
talosctl -n "$NODE" get machinestatus -o yaml
```

<div class="takeaway">Discover the failure domain before editing machine configuration.</div>

---

# Discover resources, not guesses

```bash
talosctl -n "$NODE" get rd
talosctl -n "$NODE" get volumestatus -o yaml
talosctl -n "$NODE" logs kubelet --tail 100
```

Read the resource definitions first. For isolated 1.14 workloads, inspect `logs sandboxd` too.

---

# Namespace means runtime

| Selector | Runtime target |
| --- | --- |
| `system` | Talos services; default for `containers` and `logs` |
| `cri` | Kubernetes containers |
| `taloscontainers` | Standalone `ContainerConfig` workloads |
| `inmem` | Debug runtime |

<div class="small muted rule">These are not Kubernetes namespaces. <code>image</code> defaults to <code>cri</code>.</div>

---

# Inspect a pod from the node

```bash
# Talos 1.14.2
talosctl -n "$NODE" containers --namespace cri
talosctl -n "$NODE" stats --namespace cri
talosctl -n "$NODE" logs --namespace cri "$CONTAINER_ID" --tail 100
```

Copy the actual ID from the listing. For application operations, use `kubectl`.

---

# The 1.13 flag is different

```bash
# Talos 1.13
talosctl -n "$NODE" containers --kubernetes
talosctl -n "$NODE" logs --kubernetes "$CONTAINER_ID"
```

<div class="takeaway">In tested 1.14.2 help, use <code>--namespace cri</code>, not old <code>-k</code> recipes.</div>

---

# Learn: workload ownership

```bash
kubectl -n talos-cli-demo logs deployment/heartbeat
kubectl -n talos-cli-demo rollout restart deployment/heartbeat
```

`talosctl logs --namespace cri` is node-side diagnosis. A node-side restart is not a Kubernetes rollout.

---

# Demo: two views of one workload

<div class="big-command">bash ../demos/02-kubernetes-containers/demo.sh</div>

<div class="path">Manifest: ../demos/02-kubernetes-containers/workload.yaml</div>

<div class="small muted rule">The repository demo script automates the terminal walkthrough with DemoMagic. The slides do not mutate a cluster.</div>

---

# Standalone means node-local

```bash
# Talos 1.14 only
DEMO=../demos/03-standalone-container
talosctl -n "$NODE" patch machineconfig \
  --patch-file "$DEMO/container.yaml" --dry-run
```

`ContainerConfig` is machine configuration, not a Pod or Deployment. Review the diff before applying it.

---

# Observe reconciliation

```bash
talosctl -n "$NODE" get containerlifecycle -o yaml
talosctl -n "$NODE" get containerinstancestatus -o yaml
talosctl -n "$NODE" containers --namespace taloscontainers
```

Do not query `talosctl service heartbeat`; standalone containers are not Talos services.

---

# Isolation is a configuration choice

<div class="split">
<div><strong>restricted</strong><p>Read-only root filesystem, reduced capabilities and device access. Add typed writable mounts deliberately.</p></div>
<div><strong>host access</strong><p>Host networking, host paths, privileged mode, and the machined socket carry different risks. UID 0 is host UID 0.</p></div>
</div>

<div class="path">Inspect: ../demos/03-standalone-container/container.yaml</div>

---

# Remove the declaration, not the disk

```bash
DEMO=../demos/03-standalone-container
talosctl -n "$NODE" patch machineconfig \
  --patch-file "$DEMO/delete-container.yaml" --dry-run
```

The deletion document removes the named `ContainerConfig`. It does not wipe a separately provisioned user volume.

---

# Demo: standalone lifecycle

<div class="big-command">bash ../demos/03-standalone-container/demo.sh</div>

<div class="path">Declarations: ../demos/03-standalone-container/container.yaml<br>../demos/03-standalone-container/delete-container.yaml</div>

<div class="takeaway">Look for desired state and observed state.</div>

---

# Preview a machine patch

```bash
PATCH=../demos/01-offline-config/security-profile.yaml
talosctl -n "$NODE" patch machineconfig \
  --patch-file "$PATCH" --dry-run
```

`--dry-run` previews a live patch. `talosctl validate --config worker.yaml --mode metal` validates a complete local configuration, not a fragment.

---

# Offline is a separate path

```bash
DEMO=../demos/03-standalone-container
BASE=../.state/offline/worker.yaml
OUT=../.state/offline/with-container.yaml
talosctl machineconfig patch "$BASE" \
  --patch "@$DEMO/container.yaml" --output "$OUT"
talosctl validate --config "$OUT" --mode metal
```

Run `make offline` from `demos/talos-cli/` first. Local validation is not proof of deployment.

---

# Two upgrade defaults to choose

<div class="split">
<div><strong>Workload isolation</strong><p>Upgraded nodes do not automatically receive <code>SecurityProfileConfig</code> isolation.</p><div class="path">../demos/01-offline-config/security-profile.yaml</div></div>
<div><strong>Filesystem trim</strong><p>Upgraded configs do not automatically enable weekly trim. Encrypted volumes also need discard passthrough.</p><div class="path">../demos/01-offline-config/filesystem-trim.yaml</div></div>
</div>

---

# Demo: edit without a node

<div class="big-command">bash ../demos/01-offline-config/demo.sh</div>

<div class="takeaway">Validate the resulting whole config, then decide whether and where to apply it.</div>

---

# A local QEMU cluster is different

```bash
# Run from demos/talos-cli/ in a terminal with sudo permission.
make qemu-lab
make qemu
```

This creates Talos nodes as local VMs, not guests on an existing node. The wrapper sets a private kubeconfig before creation and records lab ownership.

---

# Ask the same provisioner to show it

```bash
# Still from demos/talos-cli/; use the downloaded exact client.
sudo .state/tools/talosctl cluster show \
  --provisioner qemu --name talos-cli-demo-qemu \
  --state .state/qemu/clusters
```

The local QEMU provisioner uses host virtualization and networking. Match create/show state path and privilege boundary.

---

# Debug is an escape hatch

```bash
# Talos 1.13+
talosctl -n "$NODE" debug docker.io/library/alpine:3.22 \
  --args /bin/sh
```

Trusted image, interactive terminal, privileged node access. It is not SSH and not a persistent configuration mechanism.

---

# Native guests: development only

<div class="pin">Pinned upstream commit<br>4e2e4f3080263005f23a0b350f20e291607f0be8</div>

<p class="warn">Not released in Talos 1.13 or 1.14. The released 1.14.2 CLI has no <code>hypervisor</code> command.</p>

The following requires a matching development client and server. It is not a promise about a future release.

---

# Prepare an actual backing volume

```bash
# Development binary: inspect capability and state first.
talosctl hypervisor --help
talosctl -n "$NODE" get contentlibrarystatus -o yaml
```

`ContentLibraryConfig` requires `libvirtd` and an <strong>existing writable mounted filesystem-backed volume</strong>. The library document does not create `vm-images`.

<div class="path">../demos/04-native-vm/library.yaml</div>

---

# An ISO boot is not persistence

<div class="split">
<div><strong>Live boot</strong><p>The demo VM uses a CD-ROM image from the content library. No writable guest disk or network is declared.</p></div>
<div><strong>Install</strong><p>A persistent guest needs a separate writable storage pool, a writable VM disk, and installation onto that disk.</p></div>
</div>

<div class="path">Template: ../demos/04-native-vm/vm.yaml.template</div>

---

# Inspect before attaching console

```bash
# Development binary only
talosctl -n "$NODE" get virtualmachinediskstatus -o yaml
talosctl -n "$NODE" get virtualmachinedomainstatus -o yaml
talosctl -n "$NODE" hypervisor console talos-iso-demo
```

Console needs a Unix terminal and Admin access. Detach with Ctrl-]; Ctrl-C reaches the guest.

---

# Demo: development VM preview

```bash
# After explicit NODE, TALOSCONFIG, TALOSCTL and ISO setup
ALLOW_NATIVE_PATCH=1 bash ../demos/04-native-vm/demo.sh
```

<div class="path">../demos/04-native-vm/library.yaml<br>../demos/04-native-vm/vm.yaml.template<br>../demos/04-native-vm/stop-vm.yaml</div>

<div class="small muted rule">Run only with a matching development binary, <code>libvirtd</code>, virtualization, and an existing writable backing volume.</div>

---

# Keep the boundary visible

<div class="diagram">
  <div><b>kubectl</b><span>Desired Kubernetes workloads</span></div>
  <div><b>talosctl 1.14.2</b><span>Node state and standalone containers</span></div>
  <div><b>Development build</b><span>Native guest VM API, pinned source only</span></div>
</div>

<div class="source">Reference: ../cheat-sheet.md; <a href="https://github.com/siderolabs/talos/releases/tag/v1.14.2">Talos 1.14.2 release</a>; <a href="https://github.com/siderolabs/talos/blob/4e2e4f3080263005f23a0b350f20e291607f0be8/website/content/v1.15/reference/configuration/hypervisor/virtualmachineconfig.md">pinned VM reference</a>.</div>
