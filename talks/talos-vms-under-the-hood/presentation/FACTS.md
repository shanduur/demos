# Facts baseline

Every claim the talk makes, verified against `_out/talos` at `release-1.15` (`0589c1768`, v1.15.0-rc.0).
Paths are relative to the Talos repo. Speaker notes cite rows by ID.
Re-audit every row against the release current ~4 weeks before TalosCon 2027.

Shorthands: `H/` = `internal/app/machined/pkg/controllers/hypervisor/`, `L/` = `internal/pkg/libvirt/`,
`S/` = `internal/app/machined/pkg/controllers/storage/`, `R/` = `pkg/machinery/resources/hypervisor/`.

## Config to execution

| ID | Fact | Evidence |
|----|------|----------|
| F01 | Config document kind is `VirtualMachineConfig` (v1alpha1). | `pkg/machinery/config/types/hypervisor/virtual_machine_config.go:26` |
| F02 | Per-document `Validate()` checks name, power state, CPU, memory, firmware, video, disks, networking, guest. | `virtual_machine_config.go:490` |
| F03 | Name: non-empty, `^[A-Za-z0-9-]+$`, <= 63 chars. It is the libvirt domain name and the API ID. | `pkg/machinery/hypervisorhelpers/name.go:15-31` |
| F04 | Cross-document validation: pool references; CPU slices (skipped in container mode). | `pkg/machinery/config/container/validate.go:548-553` |
| F05 | `VirtualMachineSpecController` projects machine config into `VirtualMachineSpec` (namespace `hypervisor`). | `H/virtual_machine_spec.go:93-102` |
| F06 | `VirtualMachineDomainSpecController` renders specs to libvirt XML; "reads no machine configuration and performs no libvirt operations". Only output: `VirtualMachineDomainSpec` (exclusive). | `H/virtual_machine_domain_spec.go:39-41`, `:116-123`, `:625` |
| F07 | `VirtualMachineController` "reconciles running transient domains with virtqemud"; has **no outputs**; DomainSpec is a strong input. | `H/virtual_machine.go:45`, `:96-97`, `:183-185` |
| F08 | Before start, the libvirt client rewrites the XML: sets UUID, adds serial log capture, appends `<talos:definition configuration=... >full</talos:definition>` (two digests). | `L/domain/client.go:442-489` |
| F09 | Domain daemon: `virtqemud` at `/run/libvirt/virtqemud-sock`, `qemu:///system`. Storage: `virtstoraged`, `storage:///system`. "Deliberately not ... libvirtd". | `L/client.go:15-22` |
| F10 | Client is pure-Go `digitalocean/go-libvirt` (RPC over unix socket). | `go.mod`, `L/domain/client.go` |
| F87 | Required (`schemaRequired`): `name`, `powerState`, `cpu`(`count`), `memory`(`size`), `firmware`(`type`). A 5-field config passes `patch mc --dry-run` (L05). | `pkg/machinery/config/types/hypervisor/virtual_machine_config.go:68-98` |
| F88 | Optional with defaults: `disks` (none), `console` (both detached), `networking` (no NIC, "no network connectivity at all"), `guest` (image unmodified; `agent` defaults enabled, unused by host yet), `video` (vga on amd64), `profile` (`host`). No `cloudInit`-> no seed, seed gate skipped. | `pkg/machinery/config/types/hypervisor/virtual_machine_config.go:99-127`; `pkg/machinery/config/types/hypervisor/virtual_machine_guest.go:32-51`; `H/virtual_machine.go:711` |
| F96 | Client never takes the serial log path from rendered XML: "Never accept a log path from the rendered input." | `L/domain/client.go:457` |
| F11 | Ten hypervisor controllers registered: ContentLibrary, VirtualMachineSpec, VirtualMachineProfileSpec, CloudInitSpec, CloudInitISO, VirtualMachineDisk, VirtualMachineDomainSpec, VirtualMachineDomainStatus, VirtualMachineStatus, VirtualMachine. | `internal/app/machined/pkg/runtime/v1alpha2/v1alpha2_controller.go:306-325` |

## Startup gates

| ID | Fact | Evidence |
|----|------|----------|
| F20 | Gate 1, daemon: `ext-virtqemud` must be Running and (Healthy or Unknown). | `H/virtual_machine.go:380-391` |
| F21 | Gate 2, storage: StoragePoolStatus -> StoragePoolVolumeStatus Ready -> VirtualMachineDiskStatus Ready; held before start. | `H/virtual_machine.go:546-549`, `:950-955` |
| F22 | Gate 3, content library: Ready "once the backing volume is mounted". Images are **uploaded** (`talosctl hv content-library upload`), copied on use into pool volumes; guests never attach library files. | `R/content_library_status.go:36`; `pkg/machinery/config/types/hypervisor/content_library_config.go:51-55`; `cmd/talosctl/cmd/talos/hypervisor.go:134` |
| F23 | Gate 4, cloud-init seed must be Ready; held with a finalizer. | `H/virtual_machine.go:737-740` |
| F24 | Gate 5, LOG volume mount must be running, writable, attached. | `H/virtual_machine.go:478-491` |
| F25 | While waiting: logged "virtual machine is waiting for its disks"; status `Stage=pending`. | `H/virtual_machine.go:462`; `H/virtual_machine_status.go` |
| F26 | Seed ISO: ISO9660 + Rock Ridge, label `CIDATA`; `meta-data`, `user-data`, optional `network-config`; timestamps fixed to 2000-01-01 (deterministic). | `internal/pkg/cloudinit/iso.go:86-130` |
| F27 | Seed stored in pool as `cloud-init-<hash>.iso`, staged then hard-linked to a witness under `.cloud-init-owners/`. "A matching digest alone never authorizes adoption." | `H/cloud_init_iso.go:33`, `:208`, `:476`, `:547` |
| F28 | Blank disk: `StorageVolCreateXML` with `Allocation=0` (sparse); raw or qcow2. | `L/storage/volume.go:349-372` |
| F30 | Storage pools are libvirt `dir` pools, defined persistent; Talos drives activation. | `L/storage/client.go:357` |
| F29 | `provision.fromImage` on a writable disk **is implemented** in code; CHANGELOG still says "not implemented yet" (stale). | `R/virtual_machine_spec.go:266`; `H/internal/disks/reconcile.go:1082`; `CHANGELOG.md:747` |

## Identity, ownership, teardown

| ID | Fact | Evidence |
|----|------|----------|
| F40 | Domains are transient: `DomainCreateXML(desired, 0)`; a persistent result is an error. `DomainDefineXML` is not used. | `L/domain/client.go:414`, `:429` |
| F41 | Stop/remove = `DomainDestroy`. `DomainUndefineFlags` only cleans up legacy persistent domains. | `L/domain/client.go:630`, `:762` |
| F42 | Domain UUID = hash(machine UUID + VM name) in a fixed Talos namespace. | `L/domain/client.go:106-112` |
| F43 | Ownership = UUID match **and** `<talos:definition>` metadata (`https://talos.dev/libvirt/domain`). Name prefix is not used. | `L/domain/client.go:325`, `:435`, `:591-604` |
| F44 | Controller refuses to adopt an unclaimed domain and won't remove one. | `H/virtual_machine.go:530`, `:1201-1206` |
| F45 | Claim = finalizer on DomainSpec, taken before libvirt sees the XML, released after the domain is gone. | `H/virtual_machine.go:556-560`, `:1366` |
| F46 | Finalizer holds also on each disk status, storage volume status and cloud-init status. | `H/virtual_machine.go:737-740`, `:950-955` |
| F47 | Node shutdown barrier: `VirtualMachineShutdownTimeout = 10m`; runs before `stopServices` (virtqemud must be up). Force-destroy 30s before deadline. | `pkg/machinery/constants/constants.go:593`; `internal/app/machined/pkg/runtime/v1alpha1/v1alpha1_sequencer_tasks.go:1953-1960`; `H/virtual_machine.go:352` |
| F48 | Volumes are adopted by name after reboot; format mismatch refused; never shrunk. | `S/storage_pool_volume.go:1183-1187`, `:974`, `:1219` |
| F49 | Volume controller "never deletes a volume". No `StorageVolDelete` call exists in `internal/`, `pkg/`, `cmd/`. | `S/storage_pool_volume.go:84` |
| F50 | Pool removal = stop + undefine; "never deletes a storage pool's data ... or calls StoragePoolDelete". | `L/storage/client.go:455-457` |
| F51 | Exception: retired seed ISOs **are** deleted. | `H/cloud_init_iso.go:643` (`removeRetiredISO`) |
| F52 | Cleanup reclaims only hidden copy-on-use witnesses: "Public volumes remain pool-owned even after the VM configuration is withdrawn." Runs at most once a minute. | `S/storage_pool_volume_cleanup.go:28`, `:162` |
| F53 | Teardown order once the domain is gone (`releaseStopped`): disks -> seeds -> DomainSpec claim. | `H/virtual_machine.go:1344-1367` |

## Change and observation

| ID | Fact | Evidence |
|----|------|----------|
| F60 | `Start` replaces an owned domain when its definition changes: "Replacing a running domain interrupts the guest." | `L/domain/client.go:373-410` |
| F61 | Profile-independent digest strips only machine type, CPU mode/model/features, `<clock>`. "Topology, vCPU count, tuning, memory, devices ... remain." | `L/domain/client.go:507-541` |
| F62 | `needsRestart`: restart iff `Full` differs **and** `Configuration` differs (or is missing). So profile-only edits are deferred; sizing/device edits destroy + recreate. | `L/domain/client.go:552-576` |
| F63 | No live apply / hot-plug path. | absence: no setvcpus/attach-device calls in `L/domain/` |
| F64 | No "pending" indicator for deferred profile edits; status stays Ready. Only "domain definition has not caught up" while DomainSpec lags. | `H/virtual_machine_status.go:282` |
| F65 | Profile field: omission selects builtin `host`; builtins `host`, `legacy`, `passthrough`; amd64 only. | `virtual_machine_config.go:76-78`; `CHANGELOG.md:680-686` |
| F66 | Graceful reboot keeps the domain (`on_reboot=restart`)-> does **not** apply deferred profile. Forced reboot calls `Remove`; the controller recreates from the current DomainSpec (domain absent -> `needsRestart` true)-> applies. | `L/domain/client.go:694`, `:718`; `internal/app/hypervisord/power.go:82` |
| F67 | `VirtualMachineDomainStatus` = raw libvirt observation (PowerState, MemoryKiB, VCPUs, ...). | `R/virtual_machine_domain_status.go:30-35` |
| F68 | `VirtualMachineStatus` = observed `PowerState` + `Stage` (unknown/pending/ready/error), separate fields. | `R/virtual_machine_status.go:35-38` |
| F69 | CLI: `talosctl hypervisor` (alias `hv`) `start|stop|reboot`, `--graceful` default true; `console`, `vnc`, `screenshot`, `content-library list|upload|delete`. | `cmd/talosctl/cmd/talos/hypervisor*.go` |
| F70 | Power override: written by API, never persisted ("a reboot drops it"), wins over config while present. | `R/virtual_machine_power_override.go:22-23` |
| F71 | Graceful stop = ACPI power button, re-pressed every 30s, no upper bound ("Nothing here bounds the wait"). Status shows graceful-stop-pending. | `L/domain/client.go:676`; `H/virtual_machine.go:78`, `:1212`; `H/virtual_machine_status.go:415` |
| F72 | Unrenderable spec while running -> forced stop. | `H/virtual_machine_domain_spec.go:244` |
| F89 | Graceful reboot = `DomainReboot(..., DomainRebootAcpiPowerBtn)`; "delivered rather than obeyed"; domain, definition, metadata survive (libvirt default `on_reboot=restart`, not overridden). Comment: with `destroy`, the controller "would cold-boot it from the definition which is live". | `L/domain/client.go:688-721` |
| F90 | Forced reboot (`--graceful=false`) = `client.Remove`; controller defines it again from the live configuration. | `internal/app/hypervisord/power.go:79-91` |
| F91 | Reboot leaves desired power state alone (no override). Refused (FailedPrecondition) unless driven to running, no pending stop, status observed current generation, Stage=ready ("taking down a guest which cannot be defined again"). | `internal/app/hypervisord/power.go:59-60`, `:226-290` |
| F92 | `powerState: suspended` passes config and renderer validation, but `VirtualMachineController` returns "unsupported power state". No `DomainSuspend` call exists. | `pkg/machinery/hypervisorhelpers/power_state.go:17`; `H/virtual_machine_domain_spec.go:1078`; `H/virtual_machine.go:525-527` |
| F93 | Removing a VM's config: teardown is always forced ("a guest which refuses to power off would hold ... every disk"). | `H/virtual_machine.go:515-522` |
| F73 | Stage becomes ready only when observed power state equals desired. | `H/virtual_machine_status.go:422-424` |

## Console and logs

| ID | Fact | Evidence |
|----|------|----------|
| F80 | `talosctl hv console`: raw terminal, bidi gRPC `ConsoleStream`, Ctrl-] (0x1d) detaches. | `internal/pkg/vmconsole/console.go:51`, `:78`, `:170` |
| F81 | One session per VM: "virtual machine console is already attached" (AlreadyExists). | `internal/app/hypervisord/service.go:114` |
| F82 | Server side: libvirt `DomainOpenConsole` on `serial0`, `DomainConsoleSafe` ("never FORCE"). | `L/domain/console.go:115-117` |
| F83 | Serial history: virtlogd writes `/var/log/vm-<uuid>-serial<i>.log`, append on. | `L/domain/client.go:501-502` |
| F84 | Bound = virtlogd default (2 MiB × 3 files); Talos sets no rotation config. Only stated in integration test. | `internal/integration/hypervisor/virtual_machine_logs.go:175` |
| F85 | Read with `talosctl logs --kind=vm <name>`; follow polls every 100ms, tail scans <= 8 MiB. Readable after VM is gone. | `cmd/talosctl/cmd/talos/logs.go:44-111`; `internal/pkg/seriallogs/seriallogs.go:23`, `:66` |
| F86 | talosctl escapes all node-supplied output (`safeout`): control sequences in logs/console history cannot drive the operator's terminal (OSC 52 clipboard, CR overwrite, CSI repaint, bidi). Visible as `\x0d`, `\x1b[...` in `logs --kind=vm`. | `cmd/talosctl/pkg/talos/safeout/safeout.go` (package doc); `cmd/talosctl/cmd/talos/logs.go:121`, `:224` |

## What's next (checked 2026-12-13)

| ID | Fact | Evidence |
|----|------|----------|
| F94 | Epic "Talos 1.16: Hypervisor" (open, by smira): sub-epics lifecycle (#15224: ballooning #14670, hot-plug/CD-ROM #14564, guest agent #15225, refactor #14737, PCI pass-through #14293, SecureBoot/TPM #14292, cloud-init #14671), resources (#15226), storage (#15215: snapshots #14668, trimming #14667, sandboxed qemu-img #14947), networking (#15216: Kubernetes #14674, SR-IOV #14708). | siderolabs/talos#15213 sub-issues |
| F95 | On `main` after 1.15: `video.enabled` (Maja Bojarska). Only hypervisor commit past `release-1.15` as of `322dbaec6`. | `34c919e8e` |

## Live verification (vmtalk, v1.15.0-rc.0, 2026-12-13)

| ID | Observed | Confirms |
|----|----------|----------|
| L01 | `ext-virtqemud/virtstoraged/virtlogd/virtlockd` Running, health `?`; VM still starts | F20 (Unknown accepted) |
| L02 | After `profile: legacy`: DomainStatus `version: 1`, `created` unchanged, stage `ready` | F62, F64 |
| L03 | After `memory: 1GiB`: DomainStatus `created` new, `memoryKiB: 1048576`, same UUID | F60, F62, F42 |
| L04 | Uploaded digest equals local `sha256sum` of the image | F22 |
| L05 | 5-field VirtualMachineConfig (`tiny`) accepted by `patch mc --dry-run` | F87 |
| L06 | `hv reboot demo`: rc 0, DomainStatus `created` unchanged | F89 |
| L07 | `hv reboot demo --graceful=false`: DomainStatus `created` new | F90 |
| L08 | `hv reboot` after `hv stop`: `FailedPrecondition: virtual machine is not driven towards running` | F91 |

## Resource names for `talosctl get`

Automatic COSI aliases (`cosi-project/runtime` v1.17.1 `resource_definition.go:86-113`): lowercase singular and plural.
Initials collide (`vms` = VirtualMachineSpecs **and** VirtualMachineStatuses; `vmds` = DomainSpecs **and** DomainStatuses): **always use full names**.

| Resource | Use |
|----------|-----|
| `VirtualMachineSpecs.hypervisor.talos.dev` | `talosctl get virtualmachinespec` |
| `VirtualMachineDomainSpecs.hypervisor.talos.dev` | `talosctl get virtualmachinedomainspec` |
| `VirtualMachineDomainStatuses.hypervisor.talos.dev` | `talosctl get virtualmachinedomainstatus` |
| `VirtualMachineStatuses.hypervisor.talos.dev` | `talosctl get virtualmachinestatus` |
| `VirtualMachineProfileSpecs.hypervisor.talos.dev` | `talosctl get vmprofile` (explicit alias) |
| `StoragePoolVolumeStatuses.storage.talos.dev` | `talosctl get storagepoolvolumestatus` |

## Credits

| Item | Author | Commit |
|------|--------|--------|
| Domain translation | Mateusz Urbanek | b6ec9e7d8 |
| Domain reconciliation | Mateusz Urbanek | d5393f3ef |
| VirtualMachineStatus | Mateusz Urbanek | cb9852c4e |
| Serial console streaming | Mateusz Urbanek | b77b8b8bc |
| Persistent serial logs | Mateusz Urbanek | 4194ca142 |
| Cloud-init seed | Mateusz Urbanek | 1227b2b84 |
| Blank disks | Mateusz Urbanek | 2682d461e |
| Hardware profiles (incl. deferral) | Mateusz Urbanek | 835a11cec |
| Screenshot | Maja Bojarska | 97b444166, 6f24f388e, c7334f8cb |
