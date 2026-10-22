# Airgapped Talos

Original QEMU image-cache demo. All scenario-specific files are in this directory:
`demo.sh`, `pre-demo.sh`, `commands.sh`, `images.txt`, `apps/`, and `patches/`.
DemoMagic is shared at `../../lib/demo-magic.sh`.

## Run

This historical demo requires the Talos source checkout at
`/home/shanduur/Repos/shanduur/talos`, its development build tooling, a local
registry at `127.0.0.1:5005`, Linux/QEMU/sudo, Docker, kubectl, yq, and curl.
It retains the original development image tags, subnet, advertised addresses,
and registry settings. Review them for your machine before running.

From the repository root:

```bash
cd demos/airgapped
bash pre-demo.sh
bash demo.sh -d -n
```

Preparation builds images and creates the image cache in the Talos checkout's
`_out/`, then copies the image list here for presentation. `commands.sh` is the
original command outline, not an additional runnable demo or setup entrypoint.

The walkthrough creates a multi-node QEMU cluster, deploys nginx, opens a
port-forward, and finishes in an interactive REPL. Exit the REPL to trigger the
original cleanup traps. These legacy traps and cluster commands are unchanged;
this is **not** the workshop's ownership-guarded disposable Docker lab.

This reorganization checks script syntax and relocated file resolution. It does
not claim a fresh live run of this development-build scenario.
