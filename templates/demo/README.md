# Add a demo

From the repository root:

```bash
cp -R templates/demo demos/my-demo
cd demos/my-demo
```

Replace this README with the demo's purpose, prerequisites, preparation, execution,
and cleanup instructions. Replace the sample commands in `demo.sh`; the template
itself is interactive and is not a complete automatic walkthrough.

- Put preparation in `pre-demo.sh` when the scenario needs it.
- Keep patches, manifests, image lists, and other assets in this demo directory.
- Source `../../lib/demo-magic.sh` using `SCRIPT_DIR`, not the caller's directory.
- Resolve local assets relative to `SCRIPT_DIR`, even when commands change directories.
- Keep generated credentials and state out of Git.
- Make mutations target an explicitly owned disposable environment.
- Verify preparation and execution separately before presenting.

For automatic walkthroughs, use DemoMagic's `-d -n` options and avoid the template's
interactive `cmd`/`repl` calls. See the [DemoMagic documentation](https://github.com/paxtonhare/demo-magic)
and the guarded examples under [demos/talos-cli](../../demos/talos-cli/README.md).
