#!/usr/bin/env python3
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
manifest = (root / 'roles/shared/ui-parity-manifest.md').read_text().splitlines()
rows = []
for line in manifest:
    if line.startswith('| ') and not line.startswith('| id |') and not line.startswith('|---'):
        parts = [p.strip() for p in line.strip().strip('|').split('|')]
        if len(parts) >= 8 and parts[0] and parts[0] != 'scan #':
            rows.append({
                'id': parts[0], 'type': parts[1], 'label': parts[2], 'source': parts[3],
                'action': parts[4], 'status': parts[5], 'test_id': parts[6].strip('`').strip('`'), 'notes': parts[7],
            })
# keep only manifest rows (not appendix scan rows)
manifest_rows = [r for r in rows if not r['id'].isdigit()]
out = root / 'WebClient/e2e/ui-parity.manifest.json'
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps(manifest_rows, ensure_ascii=False, indent=2) + '\n')
print(f'wrote {len(manifest_rows)} rows to {out}')
