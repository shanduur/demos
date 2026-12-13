---
theme: ./theme
title: "Talos can run VMs now. Here's how it works."
author: Mateusz Urbanek
layout: cover
---

# Talos can run VMs now. Here's how it works.

Mateusz Urbanek

Sidero Labs

<!--
[0:00] Hi, I'm Mateusz. I work on Talos at Sidero Labs, and over the 1.15 cycle I built a good part
of how Talos runs virtual machines. This is an implementation talk: how a VM goes from a config
document to a running guest, and the decisions that keep that safe.
-->

---
layout: two-cols-header
---

# About me

::left::

**Mateusz Urbanek**<br>
Sidero Labs

<div class="trivia">

<!-- TODO(you): replace with your trivia -->
- TODO trivia 1
- TODO trivia 2
- TODO trivia 3

</div>

::right::

<!-- TODO(you): drop photos in images/ and swap each div for <img src="./images/1.jpg"> (the ./ makes Vite bundle it; bare paths fail the build) -->
<div class="photos">
  <div class="photo-ph">photo 1</div>
  <div class="photo-ph">photo 2</div>
  <div class="photo-ph">photo 3</div>
  <div class="photo-ph">photo 4</div>
</div>

<style>
.trivia { margin-top: 10px; opacity: .85; font-size: .9em; }
.photos { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
.photos > * { aspect-ratio: 4 / 3; width: 100%; object-fit: cover; border-radius: 6px; }
.photo-ph {
  border: 2px dashed #999; color: #999; display: flex;
  align-items: center; justify-content: center; font-size: .8em;
}
</style>

<!--
[0:15] Keep this short, 30 seconds. Other work of mine comes up where it fits: start/stop/reboot API,
the virtqemud readiness gate, domain XML schema validation, content-library API.
Sources: FACTS "Credits".
-->

---

# Last year, at TalosCon 2026

<div class="future">
  <div class="workload today">
    <div class="wl-name">Kubernetes</div>
    <div class="wl-sub">today</div>
  </div>
  <div class="workload">
    <div class="wl-name">Bare containers</div>
    <div class="wl-sub">no Kubernetes needed</div>
  </div>
  <div class="workload promised">
    <div class="wl-name">Virtual machines</div>
    <div class="wl-sub">Talos Hypervisor</div>
  </div>
  <div class="foundation">
    <span><b>COSI</b> &amp; reconciliation</span>
    <span class="foundation-note">still powering everything</span>
  </div>
</div>

<div v-click class="future-punch">

This talk: **how the VM box works**, one controller at a time

</div>

<p class="credit">Slide rebuilt from <em>Talos Linux: The OS That Never Stops Reconciling</em>, Andrey Smirnov, TalosCon 2026</p>

<a class="credit-qr" href="https://smira.github.io/talks/taloscon2026-never-stops-reconciling/#/1" target="_blank">
  <img src="./images/never-stops-reconciling-qr.svg" alt="QR code: Andrey's TalosCon 2026 slides">
  <span>Andrey's slides</span>
</a>

<style>
.future {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 14px;
  margin-top: 4px;
}
.workload {
  display: flex;
  flex-direction: column;
  justify-content: center;
  height: 110px;
  padding: 0 18px;
  border: 2px solid var(--tc-teal);
  border-radius: 10px;
  background: #eef7f8;
}
.workload.today {
  border-color: var(--tc-blue);
  background: #e9f0f8;
}
.workload.promised {
  border-color: var(--tc-pink);
  background: #fdeef5;
}
.wl-name {
  font-size: 24px;
  font-weight: 800;
  line-height: 1.15;
}
.wl-sub {
  margin-top: 4px;
  font-size: 16px;
  color: var(--tc-muted);
}
.foundation {
  grid-column: 1 / -1;
  display: flex;
  align-items: center;
  height: 50px;
  padding: 0 18px;
  border-radius: 10px;
  background: linear-gradient(90deg, var(--tc-pink), var(--tc-purple) 45%, var(--tc-blue));
  color: #ffffff;
  font-size: 19px;
}
.foundation-note {
  margin-left: auto;
  font-weight: 700;
}
.future-punch {
  margin-top: 26px;
  font-size: 26px;
}
.future-punch strong {
  color: var(--tc-pink);
}
.credit {
  position: absolute;
  bottom: 0;
  font-size: 12px;
  color: var(--tc-muted);
}
.credit-qr {
  position: absolute;
  right: 0;
  bottom: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 2px;
  font-size: 11px;
  color: var(--tc-muted);
  text-decoration: none;
}
.credit-qr img {
  width: 96px;
  height: 96px;
}
</style>

<!--
[0:45] Last year Andrey closed his talk with this slide: Talos is going to run virtual machines,
built on the same controllers and resources as everything else. That shipped in 1.15.
Today I'll open the pink box.
-->

---

# Agenda

- Primer: resources, controllers, finalizers
- Config to execution
- Startup gates
- Identity, ownership, teardown
- Change, reboot and observation
- What's next
- Demo

<!--
[1:15] Five blocks, a look ahead and a recorded demo. Scope: the 1.15 implementation. No live migration,
no HA orchestration, not a complete virtualization platform.
-->

---
layout: two-cols-header
---

# Primer: everything is a resource

::left::

<v-clicks>

- **Resource**: typed metadata + spec, one owner writes it
- **Controller**: inputs -> outputs, re-runs when an input changes
- **Finalizer**: "I still depend on this, don't destroy it yet"
- Ten controllers make up the hypervisor

</v-clicks>

::right::

<div v-click="1" class="primer-code">

```yaml
# talosctl get virtualmachinestatus demo -o yaml
metadata:
  namespace: hypervisor
  type: VirtualMachineStatuses.hypervisor.talos.dev
  id: demo
  owner: hypervisor.VirtualMachineStatusController
spec:
  powerState: running
  stage: ready
  stateSince: 2026-12-13T11:28:07Z
```

</div>

<style>
.primer-code {
  --slidev-code-font-size: 12px;
  --slidev-code-line-height: 19px;
}
.tc-col-left li {
  margin-bottom: 12px;
}
</style>

<!--
[1:30] Two-minute primer, because everything later depends on it.
A resource is typed metadata plus a spec; exactly one controller owns and writes it.
A controller declares inputs and outputs and runs again whenever an input changes.
A finalizer is how one controller tells another "I still need this, don't tear it down".
The hypervisor is ten such controllers.
Captured from the demo recording (v1.15.0-rc.0, 0589c176), trimmed to the fields that matter.
Sources: F11, F68.
-->

---
layout: section
---

# Config to execution

<!-- [3:00] -->

---
layout: two-cols-header
---

# One document per VM

::left::

<div class="code-doc">

```yaml {all|1-10|11-23}
apiVersion: v1alpha1
kind: VirtualMachineConfig
name: demo
powerState: running
cpu:
  count: 1
memory:
  size: 512MiB
firmware:
  type: bios
# everything below is optional
disks:
  - name: system
    pool: pool1
    size: 4GiB
    provision:
      fromImage:
        library: images
        file: guest.qcow2
guest:
  cloudInit:
    pool: pool1
    metaData: "instance-id: demo-001"
```

</div>

::right::

<v-clicks at="1">

- **Required**: name, `powerState`, `cpu.count`, `memory.size`, `firmware.type`
- **Optional**, each with a default:
  - no `disks` -> no disks
  - no `guest.cloudInit` -> no seed, no seed gate
  - no `networking` -> no NIC at all
  - no `console` -> serial and VNC detached
  - no `profile` -> builtin `host`
  - no `guest.agent` -> agent channel on

</v-clicks>

<style>
.code-doc {
  --slidev-code-font-size: 11px;
  --slidev-code-line-height: 14px;
}
.tc-col-left .tc-col-right li {
  font-size: 18px;
  margin-bottom: 4px;
}
</style>

<!--
[3:00] This is the demo VM, trimmed. Five things are required, and that's all: a name,
the power state to drive towards, a CPU count, memory and firmware.
(click) That alone is a valid VM. It boots nothing, but it's valid.
(click) Everything else is opt-in. Cloud-init is the usual surprise: leave it out and no seed ISO
is built, and the controller skips that gate entirely. Same for networking: no interfaces means
no network, not a default bridge. The guest-agent channel is on by default, but the host doesn't
use it yet. That's on the roadmap.
Sources: F01-F03, F87, F88, L05.
-->

---
clicks: 4
---

# From a document to a domain

<PipelineDiagram />

<!--
[4:00] A VirtualMachineConfig is a machine config document. It is validated twice: by itself
(name, CPU, memory, disks, networking, guest) and against the other documents (pool references).
VirtualMachineSpecController projects it into VirtualMachineSpec: typed desired state.
(click) VirtualMachineDomainSpecController renders that into libvirt domain XML.
It reads no machine configuration and makes no libvirt calls.
(click) That dashed line is the important one. Only VirtualMachineController talks to virtqemud,
and it has no outputs at all. Note: we never "define" a domain: it is created transient with
DomainCreateXML. Modular daemons, virtqemud, not libvirtd.
(click) Some things are added only at that last step: the UUID, the serial log file and the
ownership metadata. The renderer can never supply them.
Sources: F01-F09, F40.
-->

---
layout: two-cols-header
---

# What the renderer stores, what the client adds

::left::

<div class="code-xml">

```yaml
# talosctl get virtualmachinedomainspec demo -o yaml
metadata:
  owner: hypervisor.VirtualMachineDomainSpecController
  finalizers:
    - hypervisor.VirtualMachineController
spec:
  domainXML: |-
    <domain type="kvm">
      <name>demo</name>
      <memory unit="bytes">536870912</memory>
      <vcpu>1</vcpu>
      <cpu mode="host-model"></cpu>
      <devices>
        <disk type="file" device="disk">
          <source file=".../pool1/demo__system.img"></source>
        </disk>
        <serial type="pty"></serial>
      </devices>
    </domain>
  disks:
    - demo/system@dfd717dcab71
  cloudInit: demo@30ffff7e...
```

</div>

::right::

<v-clicks>

- No `<uuid>`, no `<metadata>`, no log file
- Right before `DomainCreateXML` the client adds:
  - `<uuid>`: derived, see later
  - `<log file="/var/log/vm-<uuid>-serial0.log">`
  - `<talos:definition>` with two digests
- *"Never accept a log path from the rendered input"*

</v-clicks>

<style>
.code-xml {
  --slidev-code-font-size: 10px;
  --slidev-code-line-height: 13px;
}
.tc-col-right li {
  font-size: 18px;
}
</style>

<!--
[5:00] Real output from the demo VM, trimmed. The rendered XML is just a resource: you can read it
before libvirt ever sees it. Note the finalizer: that's VirtualMachineController's claim.
(click) What's missing is deliberate. No UUID, no ownership metadata, no log path.
(click) Those are added by the libvirt client at the last moment. The renderer can't put a log file
on the host's filesystem, because the client never takes that path from its input.
Sources: F06, F08, F45, F83, F96.
-->

---

# Why split translation from side effects?

<v-clicks>

- Rendering is a **pure function**: spec in, XML out, testable without libvirt
- The rendered XML is a **resource**: inspectable with `talosctl get virtualmachinedomainspec`
- One place makes changes, so one place holds the **finalizers**
- If a running VM's spec can no longer be rendered -> **forced stop**

</v-clicks>

<!--
[6:00] Pure function: the renderer can be tested on its own (internal/app/machined/pkg/controllers/hypervisor/internal/domain/domain_test.go: uses libvirtxml structs only, no daemon).
The rendered XML is a resource, so it is visible before anything touches libvirt.
All side effects are in one controller, so all claims (finalizers) are too, which comes back
in the teardown section.
Edge case: if the host changes so the spec can't be rendered (say a host link vanished),
the running VM is force-stopped: a guest may not refuse it.
Sources: F06, F07, F72.
-->

---
layout: section
---

# Startup gates

<!-- [6:45] -->

---
clicks: 6
---

# Five gates before `DomainCreateXML`

<GatesDiagram />

<!--
[7:00] A guest starts only when five things hold. Each one makes the start wait, none fails it;
until then the status says Stage=pending.
(click) virtqemud running and healthy.
(click) Storage: pool, then volume, then disk status ready, and held with finalizers.
(click) Content library mounted. Images are uploaded over the API (talosctl hv content-library upload),
not downloaded, and copied into pool volumes on use. Guests never attach library files.
(click) Cloud-init seed built.
(click) And one that's easy to forget: the LOG volume must be mounted writable, because serial
history goes there.
(click) Then, and only then, DomainCreateXML.
Sources: F20-F25.
-->

---
layout: two-cols-header
---

# What gets provisioned

::left::

### Cloud-init seed <span class="opt">optional</span>

```yaml
guest:
  cloudInit:
    pool: pool1
    metaData: "instance-id: demo-001"
    userData: "#cloud-config ..."
    # networkConfig: optional
```

- NoCloud ISO, label `CIDATA`
- **Deterministic**: timestamps pinned to 2000-01-01
- New content ⇒ new ISO, old one retired

::right::

### Disks <span class="opt">optional</span>

```yaml
disks:
  - name: scratch
    pool: pool1
    size: 10GiB
    provision:
      blank: {}
      # or fromImage: {library, file}
```

- Blank: `StorageVolCreateXML`, allocation 0 (sparse)
- From an image: copied out of the content library
- Adopted by name after reboot, never shrunk

<style>
.opt {
  margin-left: 8px;
  padding: 1px 8px;
  border-radius: 6px;
  background: var(--tc-teal);
  color: #fff;
  font-size: 13px;
  vertical-align: middle;
}
.tc-col-left li, .tc-col-right li {
  font-size: 17px;
}
</style>

<!--
[8:30] Seed ISO: ISO9660 with Rock Ridge, deterministic, so the same input always gives
byte-identical output, and the ID hashes the content, so any edit creates a new ISO.
Adoption of an existing seed needs its inode witness: a matching digest alone is never enough.
Both are optional: no cloudInit means no seed and no seed gate; instance-id decides whether a
boot is a new instance, so editing userData alone changes nothing inside the guest.
Disks: sparse volume creation. After a reboot the volume is "always already there", so adoption
by name is the normal path, not a fallback. Format mismatch is refused, volumes are never shrunk.
Note for Q&A: CHANGELOG says fromImage on disks is not implemented; the code does implement it (F29).
Sources: F26-F30, F48.
-->

---
layout: section
---

# Identity, ownership, teardown

<!-- [9:45] -->

---
clicks: 5
---

# Is this domain ours? Can it go?

<OwnershipDiagram />

<!--
[10:00] Domains are transient, so after a reboot there is nothing to adopt: identity has to be
derivable.
(click) The UUID is a hash of the machine UUID and the VM name. Same name on another node,
different UUID.
(click) And the domain must carry our metadata. The name proves nothing.
(click) If a domain exists without our claim, we refuse to adopt it and we don't remove it.
(click) Teardown runs in order: the domain is destroyed, then disk and volume holds are released,
then the seed, then the claim on the DomainSpec, which can then be destroyed.
(click) What survives: volumes. Nothing in Talos deletes a volume; removing config is not deleting data.
The exception: retired seed ISOs are deleted.
Prepared answer, "why transient?": TODO in your words. Facts: no DefineXML anywhere; a persistent
domain after create is treated as an error; legacy persistent domains are undefined.
Sources: F40-F46, F49-F53.
-->

---

# Identity is derived, never stored

<div class="code-id">

```go {1-6|8-18}
// Changing the namespace changes ownership of all existing domains.
var namespace = uuid.NewHash(sha256.New(), uuid.NameSpaceURL,
    []byte("https://talos.dev/virtual-machine-domains"), 8)

func UUID(machine uuid.UUID, name string) uuid.UUID {
    return uuid.NewHash(sha256.New(), namespace, append(machine[:], []byte(name)...), 8)
}

func (c *client) createTransient(d Domain, desired string) error {
    found, err := c.rpc.DomainCreateXML(desired, 0)
    // ...
    if found.UUID != libvirt.UUID(d.UUID) {
        return fmt.Errorf("started domain %q has unexpected UUID", d.Name)
    }
    persistent, err := c.rpc.DomainIsPersistent(found)
    // ...
    if persistent != 0 {
        return fmt.Errorf("started domain %q is unexpectedly persistent", d.Name)
    }
```

</div>


<style>
.code-id {
  --slidev-code-font-size: 12px;
  --slidev-code-line-height: 17px;
}
.src {
  margin-top: 6px;
  font-size: 12px;
  color: var(--tc-muted);
}
</style>

<!--
[11:15] The code behind the diagram, lightly trimmed (internal/pkg/libvirt/domain/client.go). The UUID is a hash: machine UUID plus
VM name, in a fixed Talos namespace. Nothing to persist, nothing to lose; after a node reboot
the same name on the same machine gives the same UUID.
(click) And creation is transient, then checked: the UUID libvirt gives back must be the one we
derived, and the domain must not be persistent. Either surprise is an error, not a warning.
Sources: F40, F42.
-->

---

# Teardown under a deadline: node shutdown

<v-clicks>

- Shutdown waits on a **lifecycle barrier**, before services stop
- Guests get an ACPI power-off
- **10 min** deadline; anything still running is destroyed **30 s** before it
- virtqemud already down? The barrier is released, guests go with the node

</v-clicks>

<!--
[12:15] A failure case the abstract promised. During node shutdown, VMs must stop while
virtqemud is still up, so the barrier runs before services stop.
Missing the deadline doesn't fail the shutdown sequence: by then guests are being destroyed.
Sources: F47.
-->

---
layout: section
---

# Change and observation

<!-- [13:00] -->

---
clicks: 4
---

# Which edits restart a running guest?

<DigestDecision />

<!--
[13:15] Two digests are stored inside the domain's metadata in libvirt itself, so they survive
a machined restart.
(click) Change the hardware profile: the full digest changes, the configuration digest doesn't.
The guest keeps running; the new profile applies at the next stop and start.
(click) Change memory, vCPUs, disks, NICs: both change. The running domain is destroyed and
created again. That is a hard restart; there is no hot-plug path.
(click) The catch: Stage stays ready while the guest runs the old profile, and a graceful reboot
does not apply it, because the domain survives a reboot. Forced reboot or stop/start does.
This corrects the abstract: only profile changes wait for a deliberate stop/start.
Prepared answer, "why no hot-plug?": TODO in your words. Fact: no setvcpus/attach-device calls exist (F63).
Sources: F60-F66.
-->

---

# The whole decision is one expression

<div class="code-nr">

```go {4-5}
// A profile-only edit takes effect at the next stop/start. Both digests are
// stored by libvirt, so this survives a machined reconnect without pretending
// libvirt's expanded live CPU XML is identical to the requested profile.
return current.Full != desired.Full &&
    (current.Configuration == "" || current.Configuration != desired.Configuration), nil
```

</div>

<v-clicks at="1">

- `Full`: digest of the whole definition
- `Configuration`: same, minus machine type, CPU mode/model/features, `<clock>`
- Earlier in the same function: persistent or inactive domain -> **always** restart

</v-clicks>

<p class="src">internal/pkg/libvirt/domain/client.go · needsRestart</p>

<style>
.code-nr {
  --slidev-code-font-size: 15px;
  --slidev-code-line-height: 22px;
}
.src {
  margin-top: 8px;
  font-size: 12px;
  color: var(--tc-muted);
}
</style>

<!--
[14:30] This is the entire rule from the diagram. Restart only when the full digest changed AND
the profile-independent one changed too (or is missing, on a domain from before digests existed).
(click) What "profile-independent" strips is short: machine type, CPU mode and model and features,
and the clock. Topology, vCPU count, memory, devices all stay in.
(click) And before this line: a domain that's persistent or not running is always recreated.
Sources: F61, F62.
-->

---

# Reboot: two kinds, on purpose

<div class="code-rb">

```go {all|1-3|4-6}
// Force means the domain goes away; the controller which owns it defines it
// again from the configuration which is live.
reboot := client.Reboot
if in.GetForce() {
    reboot = client.Remove
}
```

</div>

<div class="reboot">
<div v-click="1">

### `talosctl hv reboot demo`

- `DomainReboot(..., AcpiPowerBtn)`: the guest is **asked**
- Domain, definition, ownership **survive** (`on_reboot=restart`)
- Downstream sees nothing change -> deferred profile **not** applied

</div>
<div v-click="2">

### `... --graceful=false`

- `DomainDestroy`, then the controller recreates it
- From the **live** DomainSpec -> pending edits **apply**
- Same derived UUID

</div>
</div>

<div v-click="3" class="reboot-note">

Both: refused unless the VM is driven to running **and** Stage=ready · desired power state untouched

</div>

<style>
.code-rb {
  --slidev-code-font-size: 12px;
  --slidev-code-line-height: 17px;
}
.reboot {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 24px;
  margin-top: 8px;
}
.reboot h3 {
  font-size: 19px;
  margin-bottom: 4px;
}
.reboot li {
  font-size: 17px;
}
.reboot-note {
  margin-top: 4px;
  font-size: 17px;
  color: var(--tc-pink);
}
</style>

<!--
[15:15] People ask how reboot works, and the answer is: two different operations, on purpose.
(click) Graceful presses the virtual ACPI button with "reboot" semantics. libvirt keeps the domain
object, so its definition and our metadata are unchanged and no controller sees anything happen.
That is exactly why a graceful reboot does NOT apply a deferred profile edit. If we set
on_reboot=destroy instead, every guest-initiated reboot would look like the domain vanishing,
and the controller would cold-boot it from whatever the config says now. (TODO confirm in your words) We didn't want a
reboot from inside the guest to be a config rollout.
A reboot started inside the guest takes the same path.
(click) Forced is Remove: destroy the domain and let the controller do what it always does with a
missing domain: create it again from the live spec. So that's how you roll out a deferred profile.
(click) Guards: the API refuses a reboot unless the VM is being driven to running and is Ready:
"taking down an unready definition would be taking down a guest which cannot be defined again".
Reboot does not write a power override, unlike start/stop.
Live-checked: graceful keeps DomainStatus.created, forced gives a new one, reboot during a pending
stop returns FailedPrecondition "virtual machine is not driven towards running".
Sources: F66, F89-F91, L06-L08.
-->

---

# Observed state, desired state, and the console

<table>
  <thead>
    <tr><th>Resource / path</th><th>Tells you</th></tr>
  </thead>
  <tbody>
    <tr v-click><td><code>VirtualMachineDomainStatus</code></td><td>raw libvirt view: power, memory, vCPUs</td></tr>
    <tr v-click><td><code>VirtualMachineStatus</code></td><td><code>powerState</code> observed + <code>stage</code> of reconciliation</td></tr>
    <tr v-click><td><code>talosctl hv console</code></td><td>live, exclusive, interactive: one session per VM</td></tr>
    <tr v-click><td><code>talosctl logs --kind=vm</code></td><td>persisted history, readable after the VM is gone</td></tr>
  </tbody>
</table>

<!--
[16:45] Observation is separate from reconciliation: power state and stage are different fields,
and Ready means observed matches desired.
Console: raw terminal, bidirectional gRPC stream, libvirt opens serial0 in safe mode, never forced.
A second attach gets "already attached". Ctrl-] detaches.
Logs: virtlogd writes the serial output to /var/log; bounded by virtlogd's defaults (2 MiB x 3),
Talos sets none. Follow polls every 100 ms.
talosctl escapes node-supplied output: a guest can't drive your terminal through its serial log.
Sources: F67, F68, F73, F80-F86.
-->

---

# Rough edges

<v-clicks>

- Deferred profile edit: **no pending indicator**, status says ready
- Graceful stop presses the ACPI button **every 30 s, forever**: a guest can ignore it
- Unrenderable spec while running: **forced stop**, no negotiation
- `powerState: suspended` passes validation, then the controller reports **unsupported power state**
- Removing a VM's config tears it down **forced**: no ACPI, no wait

</v-clicks>

<!--
[17:45] Things to know before running this in production. Each is a deliberate trade-off or a gap
(TODO: say which is which, and whether any is fixed by the release current at the talk).
Graceful stop is "delivered, not obeyed": nothing bounds the wait except node shutdown.
Suspended: accepted by config and renderer validation, but VirtualMachineController only handles
running/stopped, and there is no DomainSuspend call anywhere.
Forced teardown on removal: a guest refusing to power off would otherwise hold every disk.
Sources: F64, F71, F72, F92, F93.
-->

---

# What's next

<div class="next">
<div v-click>

### VM lifecycle

- Hot-plug, live CD-ROM load/eject
- qemu-guest-agent support
- Memory ballooning
- PCI pass-through, SecureBoot/TPM
- Extended cloud-init

</div>
<div v-click>

### Storage &amp; networking

- Disk snapshots, image trimming
- Sandboxed `qemu-img` with limits
- Hypervisor ↔ Kubernetes networking
- SR-IOV

</div>
<div v-click>

### Resources

- CPU and I/O priority between workloads
- QoS for containers and VMs
- NUMA integration coverage

</div>
</div>

<p class="src">Tracked in siderolabs/talos#15213 "Talos 1.16: Hypervisor". Plans, not promises.</p>

<style>
.next {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 20px;
}
.next h3 {
  font-size: 20px;
  color: var(--tc-pink);
}
.next li {
  font-size: 17px;
}
.src {
  position: absolute;
  bottom: 70px;
  font-size: 13px;
  color: var(--tc-muted);
}
</style>

<!--
[18:45] Where this goes next. Everything here is an open issue under the 1.16 hypervisor epic,
so treat it as direction, not dates.
(click) Lifecycle: hot-plug is the answer to "why does a memory edit restart my guest": today there
is no live path. The guest-agent channel is already attached by default; nothing on the host
uses it yet, but reporting guest addresses and agent-based shutdown are what it's for.
(click) Storage and networking: snapshots, and Kubernetes pods talking to VMs.
(click) Resources: with Kubernetes, kubelet handles priorities. With bare VMs, Talos has to.
Already on main since 1.15: video.enabled, a VM without a video adapter (Maja Bojarska).
RE-AUDIT before the talk: by TalosCon 2027 some of these may have shipped; move those to the
main sections.
Sources: F94, F95.
-->

---
layout: full
clicks: 4
---

<AsciinemaDemo src="demo.cast" />

<!--
[19:45] Recorded demo, pinned build: Talos v1.15.0-rc.0 (0589c176), client and node, libvirtd extension 12.10.0,
single-node QEMU dev cluster, guest Debian 13 genericcloud.
Pauses at each marker; click to continue.
1. Apply VirtualMachineConfig; spec, domainspec, status appear.
2. (click) Attach the serial console, watch it boot, detach.
3. (click) Switch profile to legacy: status stays ready, domain untouched.
4. (click) Bump memory: domain replaced.
   Guest noise you may see: networkd-wait-online FAILED (the VM has no NIC), and in the history
   ssh.service FAILED on the guest's second boot. Both are Debian-side, not Talos.
5. (click) Serial history with talosctl logs --kind=vm. The \x0d / \x1b you see is talosctl escaping
   guest output on purpose (F86): the guest can't inject escape sequences into your terminal.
Live-verified: FACTS L01-L04.
-->

---
layout: end
contacts:
  - name: Mateusz Urbanek
    role: Sidero Labs
---

# Talos can run VMs now.

<p>Thank you</p>

<!--
[24:00] Q&A.
Prepared answers (TODO: your words):
- Why not KubeVirt?
- Live migration? Out of scope for 1.15.
- Why transient domains? See teardown slide notes.
- Hot-plug? Not implemented: sizing/device edits replace the domain (F62, F63). Tracked: talos#14564.
- Suspend? Accepted by validation, not implemented (F92).
- Guest agent? Channel attached by default, unused by the host yet; talos#15225.
-->
