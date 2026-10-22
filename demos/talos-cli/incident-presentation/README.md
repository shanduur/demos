# Nie ma SSH. Jest awaria.

Short Polish talk and automatic DemoMagic walkthrough. Target duration: 15–20 minutes including the demo.

## Present the slides

Use Node.js 24 and npm for the deck. Docker is required only for the live demo, not for slides or PDF export.

From `demos/talos-cli/`:

```bash
make incident-install
make incident-slides
```

Open http://localhost:3038. Press `p` for presenter mode and speaker notes.

The dev server listens on `0.0.0.0:3038` and accepts any Host header. It is reachable from other machines using this host's IP address. Use it only on trusted networks.

```bash
make incident-build incident-export
```

Static site: `incident-presentation/dist/`. PDF: `incident-presentation/talos-no-ssh.pdf`.

## Prepare the disposable lab

Requires Docker, kubectl, Bash, Python 3, curl, and internet access for initial downloads. Use Linux for the live Docker demo. The installed talosctl and Talos node image are pinned to v1.14.2. This reuses the repository's named Docker lab, not the current kubectl context.

From `demos/talos-cli/`:

```bash
make tools
make lab
make incident-prepare
```

Preparation creates an owned `talos-no-ssh-demo` namespace and schedules a heartbeat on the lab's worker. It verifies the worker IP, Docker container, and node role before allowing the incident. It does not inject a fault. Rehearse the preparation before going on stage. The workload uses BusyBox 1.37.0 and is fetched before the walkthrough.

## Run the demo

```bash
make incident
```

The script uses the repository's `lib/demo-magic.sh` with automatic execution and no Enter prompts. Set `DEMO_TYPING_SPEED=30` if `pv` is installed and simulated typing is wanted; the default prints immediately. The displayed `t` and `k` helpers always supply the lab's credentials and explicit Talos endpoint/worker. No ambient kubeconfig or talosconfig is used.

Sequence:

1. Show both nodes and the Talos connection.
2. **Apply an invalid kubelet CLI argument on the disposable worker.** This is an intentional live configuration change.
3. Wait up to 120 seconds for `Ready=False` or `Ready=Unknown`.
4. Inspect service state, kubelet logs, CRI containers, and resource definitions through the still-working Talos API.
5. Preview a node-label patch with `--dry-run`. This does not fix kubelet and is not applied.
6. Set the injected argument to `null`, which disables that CLI argument, wait for the node to become Ready, and inspect the heartbeat pod and logs. The disabled override remains in the disposable machine configuration.

A kubelet outage does not necessarily stop existing containers. A Ready node is not proof of general application health. This demo verifies its specific heartbeat workload. A worker kubelet outage is not a Kubernetes API-server outage.

An EXIT/INT/TERM trap attempts to disable the injected argument and restore kubelet after errors or interruption. SIGKILL, power loss, and an unreachable Talos API cannot be handled by a shell trap. Recover manually with:

```bash
make incident-cleanup
```

Cleanup disables the injected argument, restores kubelet, and deletes only the incident namespace with the expected ownership label. The lab remains. To remove the owned lab as well:

```bash
make teardown
```

Do not run the repository's other demos concurrently against this shared lab.

## Docker rehearsal caveat

Repeated fault/recovery cycles on the development host eventually produced a kubelet OCI mount error for `/sys/kernel/security`: `no space left on device`, despite free disk space and inodes. The recovery patch was applied, but the runtime could not start kubelet. The exact host/kernel cause is not established; a shell trap cannot repair this runtime failure.

Use a fresh owned lab between full rehearsals. If this runtime error occurs, collect evidence, then rebuild **only this disposable lab**:

```bash
make teardown
make lab incident-prepare
```

Do not prune Docker globally or change host mount limits as part of this demo.

## Scope and safety

- Docker-hosted Talos nodes share the host kernel. This is not a VM/bare-metal boot, disk, or BMC demonstration.
- The walkthrough deliberately omits host kernel-log output to avoid exposing unrelated host details. `dmesg` remains discussion material in the deck.
- No node reset, control-plane fault, etcd restore, full config dump, or debug shell is executed. The invalid kubelet argument is the only live machine-configuration mutation. Talos schema validation accepts this argument map, but kubelet rejects the unknown flag. A schema-valid config is not proof of a working service.
- Label changes are preview-only. Emergency production changes still need review and reconciliation into the canonical configuration.
- API-unavailable troubleshooting and privileged debug containers are discussion topics, not rehearsed live scenarios in this demo.
- Keep `.state/` access files private. Do not publish support bundles or packet captures without review.

## Verify

From `demos/talos-cli/`, `make check` runs the existing shell/safety/offline checks and includes the new scripts. Build and export the deck, leave `make incident-slides` running in a separate terminal, then run:

```bash
cd incident-presentation
npm run verify
```

This checks every rendered slide for overflow and browser errors, saves screenshots under `qa/`, and verifies the PDF has 12 pages. It does not run the live incident.

See `verification.md` for actual execution evidence and limits.

## References

- [Talos v1.14.2 CLI](https://github.com/siderolabs/talos/blob/v1.14.2/website/content/v1.14/reference/cli.md)
- [Slidev](https://sli.dev/guide/)
- [DemoMagic](https://github.com/paxtonhare/demo-magic)
