# Demos

Every demo lives under `demos/`, with its own scripts and configuration files.
Conference talks live under `talks/`; GitHub Pages serves `talks/index.html` as
the landing page and each talk's deck under `/<talk>/`.
The repository root is an index, not an executable demo.

| Demo | Contents |
| --- | --- |
| [Airgapped Talos](demos/airgapped/README.md) | Original QEMU image-cache and nginx walkthrough |
| [Volumes and lifecycle](demos/volumes-and-lifecycle/README.md) | Original directory/virtiofs and upgrade walkthrough |
| [Talos CLI workshop](demos/talos-cli/README.md) | Slidev deck, owned Docker/QEMU labs, and individually foldered walkthroughs |
| [Nie ma SSH. Jest awaria.](demos/talos-cli/incident-presentation/README.md) | Short Polish Slidev talk and the `06-no-ssh-incident` walkthrough |
| [Talos can run VMs now](talks/talos-vms-under-the-hood/presentation/README.md) | TalosCon 2027 deck with recorded demo, published to Pages |

## Short no-SSH talk

```bash
cd demos/talos-cli
make incident-install incident-slides
```

The presentation uses port 3038 and binds to all interfaces; use a trusted network.
The live incident has separate preparation and cleanup instructions in its README.

## Layout

```text
demos/
  airgapped/                  # demo.sh, pre-demo.sh, apps, patches, image list
  volumes-and-lifecycle/      # demo.sh and volume patches
  talos-cli/
    demos/                   # Each numbered walkthrough owns its scripts/YAML
    presentation/            # Full workshop slides
    incident-presentation/   # Short no-SSH talk
    scripts/                 # Shared, guarded lab tooling
    tests/
talks/
  index.html                 # Pages landing page: list of talks
  talos-vms-under-the-hood/  # TalosCon 2027 deck (presentation/)
lib/
  demo-magic.sh               # One vendored helper shared by all demos
templates/
  demo/                      # Starter script and authoring instructions
```

The original airgapped and lifecycle demos require the author's Talos development
build environment. Their READMEs retain those prerequisites; they are not part of
the released v1.14.2 lab. See the workshop's [verification report](demos/talos-cli/verification.md)
for tested and untested paths.

To add a demo, start with [templates/demo](templates/demo/README.md). Keep its
assets inside its own directory; share helpers through `lib/` instead of copying them.
