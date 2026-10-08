# Verification

Verified locally on Linux with the official Talos v1.14.2 client.
This report describes execution, not simulated terminal output.

## Executed

* Official client download and SHA-256 verification against the release checksum file.
* `make check`: 20 Bash scripts parsed, ShellCheck warning/error gate, 16 executable
  safety/status/ownership tests, and the real offline Talos configuration validator.
* Offline generation, standalone-container addition/deletion, `SecurityProfileConfig`,
  and `FilesystemTrimConfig` patches all validated for metal mode. Generated PKI and
  full machine configs remained under ignored `.state/`.
* Created the Docker lab with one controlplane and one worker, then successfully
  exercised reuse, cleanup, teardown and recreation using the separate scripts.
* Kubernetes Deployment became available; actual pod logs and node-side CRI
  containers/stats were retrieved. Namespace cleanup completed.
* Standalone container reached running state with a real PID and heartbeat logs.
  Lifecycle/instance resources and the `taloscontainers` runtime were inspected.
* Replayed the standalone demo twice. The live `ContainerSpec` retained exactly one
  `/bin/sh` entrypoint and the intended two arguments. Deletion waited until the
  instance status disappeared before re-adding the declaration.
* Native volume, library, storage pool, rendered VM, stop and delete documents validated
  offline with the existing local development client `v1.15.0-alpha.0-129-g737f66d78`.
  This client is newer than the pinned reference; the content-free fixture digest was
  used only for schema validation. No ISO upload or VM runtime success is implied.
* The released client was rejected by native-VM preflight before node access.
* The exact Docker cheat-sheet creation block ran with an isolated HOME and a deliberately
  invalid ambient kubeconfig; its private kubeconfig was created, both nodes were Ready,
  and the ambient file remained byte-identical. The owned excerpt lab was removed.
* Ten ownership tests use deliberately synthetic resources/client mocks. They cover
  failed-before-create, consumed cleanup authorization, same-name resource reuse,
  altered configuration, replacement of a host behind the same node/config path, empty
  hardware streams and retained-library backing identity; they are not runtime proof.
  The failed-before-create test fails against the frozen original demo body (counterfactual RED).
* The 28-slide production build and PDF export passed. Playwright checked every slide
  for horizontal/vertical overflow, asserted 28 PDF pages, and captured representative
  screenshots for visual inspection. All fenced Bash examples in deck/reference parsed.
* Ownership checks refused unowned/partial lab state. Demo-magic preserved command
  failure instead of hiding it behind a terminal reset.

## Upstream dependency audit

The locked stock Slidev development stack reports 21 npm advisories: 10 high,
9 moderate and 2 low. This is **not a clean dependency audit**. Some affected
transitive packages have no compatible published fix; no blanket `audit fix --force`
was applied or advisory suppressed. Keep authoring previews local-only and use
trusted deck/assets. The static build and PDF need no running dev server.
Review upstream fixes before exposing an authoring server.

## Boundaries

* QEMU provisioning was attempted, but the privileged command could not obtain sudo
  authorization in the noninteractive execution environment. No QEMU guest boot,
  disk persistence, or QEMU-hosted workload success is claimed. Use `make qemu-lab`
  from an interactive terminal with appropriate sudo permissions.
* Native guest VM examples are pinned development-only references, not released
  features. No native guest boot, console session, storage allocation, or disk-only
  persistence test was performed. They require a matching development client/server,
  `libvirtd`, an explicitly selected disposable host, and existing writable volumes.
* The Docker node exposes no SystemInformation resource; the live UUID lookup was
  correctly rejected and the owned probe lab removed. Positive native-host UUID lookup
  is not claimed from that Docker-mode probe; its field shape follows tagged source.
* The ISO-only VM example is intentionally not a persistent installation.
* Optional volume/storage-pool YAML is not applied automatically. No production node
  was patched, no arbitrary disk was wiped, and no fake API output substitutes for an
  unavailable runtime test.

The GitHub workflow runs offline/script checks and a production Slidev build. It does
not imply live QEMU/native VM coverage.
