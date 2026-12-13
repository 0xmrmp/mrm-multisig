#!/usr/bin/env python3
"""Freeze scope hashes without reading secrets, runtime artifacts or Git metadata."""
import hashlib
import json
from pathlib import Path
root = Path(__file__).resolve().parents[1]
files = sorted(p for directory in ['src', 'test', 'script', 'scripts']
               for p in (root / directory).rglob('*') if p.suffix in {'.sol', '.py'})
files += [root / 'foundry.toml']
manifest = {p.relative_to(root).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
(root / 'docs/source-hashes.json').write_text(json.dumps(manifest, indent=2) + '\n')
print(f'Updated {len(manifest)} source hashes; no runtime or secret material included.')
