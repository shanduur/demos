"""Syntax-check only the new Talos scripts."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
files = sorted((root / "scripts").glob("*.sh")) + sorted((root / "demos").glob("*/*.sh"))
for path in files:
    subprocess.run(["bash", "-n", str(path)], check=True)
print(f"PASS: {len(files)} Bash scripts parse")
