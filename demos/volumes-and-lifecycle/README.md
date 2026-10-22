# Talos volumes and lifecycle

Original QEMU walkthrough for directory volumes, virtiofs, and a node upgrade.
The entrypoint is `demo.sh`; its manifests live in `patches/`.
DemoMagic is shared at `../../lib/demo-magic.sh`.

## Run

Requires the Talos development checkout at `/home/shanduur/Repos/shanduur/talos`,
the original installer images in the local registry, `_out/metal-amd64.iso`,
Linux/QEMU/sudo, kubectl, and yq. Review the pinned development tags, subnet,
registry mirrors, and upgrade destination in `demo.sh` before running. This
scenario expects its build artifacts to exist; it does not have a setup script.

From the repository root:

```bash
cd demos/volumes-and-lifecycle
bash demo.sh -d -n
```

The script creates a multi-node QEMU cluster, applies the local directory and
virtiofs patches, upgrades a node, and opens an interactive REPL. Exit the REPL
to trigger its original cleanup traps. These legacy traps and cluster commands
are unchanged; this is **not** the workshop's ownership-guarded lab.

This reorganization checks script syntax and relocated file resolution. It does
not claim a fresh live run of this development-build scenario.
