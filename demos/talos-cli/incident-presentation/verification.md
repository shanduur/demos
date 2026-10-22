# Verification

Executed on the development Linux host against real Docker-hosted Talos v1.14.2 nodes. Target talk duration is 15–20 minutes; this is not a measured narration duration.

## Passed

- `npm ci --no-audit --no-fund`: clean dependency installation from the included `package-lock.json`.
- Packaged source was extracted into a clean directory: `npm ci --offline --no-audit --no-fund` and `npm run build` passed; `make tools lint safety` downloaded/checksummed the real client and passed all 20 tests there as well.
- `npm run build`: production Slidev site generated.
- `npm run export`: 12-page PDF generated.
- `npm run verify`: all 12 slides rendered without detected overflow or uncaught page errors. Screenshots were also visually inspected.
- `SLIDEV_URL=http://127.0.0.1:3037 npm run verify` against `vite preview`: same checks passed against the built production site.
- `make check`: 24 Bash scripts parse, ShellCheck passes, 20 unit tests pass, and the repository's offline configuration validation completes.
- New safety tests also pass with `TALOSCTL=/nonexistent-test-client`. Only the version prerequisite is stubbed in those negative-path tests; live rehearsals use the actual downloaded client and server.
- Fresh-lab normal rehearsal: worker changed to `Ready=Unknown`; Talos API service/log/container/resource inspection succeeded; the recovery patch disabled the unknown flag; the worker became Ready and heartbeat logs were readable. The script printed its final PASS line.
- Fresh-lab interruption rehearsal: SIGTERM was sent to the demo process group after observing the non-Ready worker. The demo exited nonzero and its recovery trap confirmed the worker Ready.
- After the final normal rehearsal, `make incident-cleanup` removed the owned heartbeat namespace, then `make teardown` destroyed the two owned Talos containers and network. Other Docker workloads were not targeted.

## Review

Final CodeRabbit re-review completed with zero findings and the major-severity gate passed. Earlier findings and their dispositions follow.

CodeRabbit identified a valid fresh-checkout test prerequisite issue: safety tests required a downloaded client before reaching the guards under test. It was reproduced RED with a missing client and fixed by stubbing only the version prerequisite in these tests; the same invocation then passed GREEN.

A lockfile warning was checked against the repository: `demos/talos-cli/incident-presentation/package-lock.json` is included in the source changes, `git ls-files --error-unmatch` finds it, and `npm ci` succeeds. It is not a missing deliverable.

## Limits found during rehearsal

`talosctl service kubelet stop` is valid command syntax, but the running Talos v1.14.2 service rejects the operation. It is not used in the final demo. The incident instead supplies an unknown kubelet argument; schema acceptance is intentionally not runtime success.

Repeated failure/recovery cycles on the same Docker lab eventually caused an OCI mount failure for `/sys/kernel/security` with `no space left on device`, despite available disk space and inodes. The exact host/kernel cause is unproven. That attempt did not pass recovery. Fresh-lab interruption and normal runs subsequently passed. Use a fresh owned lab between full rehearsals; see README recovery instructions. No host mount limits were changed and Docker was not globally pruned.

Docker shares the host kernel. This validates the scoped configuration/service incident, not physical boot, disks, serial/BMC recovery, etcd disaster recovery, or an unreachable Talos API. Those boundaries are discussion material in the deck, not claimed live demonstrations.
