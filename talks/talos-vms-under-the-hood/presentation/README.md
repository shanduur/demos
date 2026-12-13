# Talos can run VMs now. Here's how it works.

TalosCon 2027 (USA). Slidev deck; theme in `theme/` is copied from smira/talks (`themes/taloscon2026`).

```sh
npm install
npm run dev      # present
npm run build    # static site in dist/ (CI publishes to Pages under talos-vms-under-the-hood/)
npm run export   # PDF
```

- `FACTS.md`: every claim, verified against Talos `release-1.15` with `file:line`. Speaker notes cite row IDs.
  Re-audit all rows ~4 weeks before the conference.
- `components/`: click-driven SVG diagrams (`clicks: N` in slide frontmatter must match the component header).
- `demo/`: recorded demo. `record.sh` (needs `NODE`, `TALOSCONFIG`, `TALOSCTL`, `IMAGE`) runs `demo.sh` under
  `asciinema rec` and writes `public/demo.cast`; each `mark` in `demo.sh` is a player pause / slide click.
  `demo/drive.py` provides the pty and presses Ctrl-] at the guest login prompt, so recording is unattended.
  Current `public/demo.cast`: recorded 2026-12-13 against Talos v1.15.0-rc.0 (`0589c176`) + libvirtd 12.10.0.
- `images/never-stops-reconciling-qr.svg`: QR on slide 3 linking Andrey's TalosCon 2026 deck. Regenerate with
  `npx qrcode@1.5.4 -t svg -e M -q 1 -o images/never-stops-reconciling-qr.svg 'https://smira.github.io/talks/taloscon2026-never-stops-reconciling/#/1'`.
