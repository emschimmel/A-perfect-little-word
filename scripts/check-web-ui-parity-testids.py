#!/usr/bin/env python3
import json, re, sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
manifest = (root / 'roles/shared/ui-parity-manifest.md').read_text().splitlines()
rows = []
for line in manifest:
    if line.startswith('| ') and not line.startswith('| id |') and not line.startswith('|---'):
        parts = [p.strip() for p in line.strip().strip('|').split('|')]
        if len(parts) >= 8 and parts[0] and parts[0] != 'scan #':
            rows.append({'id': parts[0], 'test_id': parts[6].strip('`').strip('`'), 'status': parts[5], 'type': parts[1]})
rows = [r for r in rows if not r['id'].isdigit()]

present = set()
anchor_only = set()
for path in [root/'WebClient/index.html', * (root/'WebClient/src').rglob('*')]:
    if path.is_file():
        try:
            text = path.read_text(errors='ignore')
        except Exception:
            continue
        for m in re.finditer(r'data-testid=["\']([^"\']+)["\']', text):
            tid = m.group(1)
            present.add(tid)
            # hidden placeholders are allowed as temporary anchors but should be replaced
            if path.name == 'index.html' and 'id="test-anchors"' in text:
                # mark ids that appear only in anchor block
                pass

html = (root/'WebClient/index.html').read_text(errors='ignore') if (root/'WebClient/index.html').exists() else ''
anchor_block = ''
m = re.search(r'<div id="test-anchors".*?</div>', html, re.S)
if m:
    anchor_block = m.group(0)
for m in re.finditer(r'data-testid=["\']([^"\']+)["\']', anchor_block):
    anchor_only.add(m.group(1))
# if id exists outside anchor block too, it's real
for tid in list(anchor_only):
    if html.replace(anchor_block, '').count(f'data-testid="{tid}"') > 0 or html.replace(anchor_block, '').count(f"data-testid='{tid}'") > 0:
        anchor_only.discard(tid)
    else:
        # also check src files
        found_real = False
        for path in (root/'WebClient/src').rglob('*'):
            if path.is_file():
                try:
                    t = path.read_text(errors='ignore')
                except Exception:
                    continue
                if f'data-testid="{tid}"' in t or f"data-testid='{tid}'" in t:
                    found_real = True
                    break
        if found_real:
            anchor_only.discard(tid)

missing = [r for r in rows if r['test_id'] not in present]
covered = [r for r in rows if r['test_id'] in present]
real = [r for r in rows if r['test_id'] in present and r['test_id'] not in anchor_only]
print(f'covered {len(covered)}/{len(rows)} manifest test_ids ({len(real)} real, {len(anchor_only)} placeholder anchors)')
if anchor_only:
    print('placeholder anchors (replace with real element data-testid):')
    for r in rows:
        if r['test_id'] in anchor_only:
            print(f'- {r["id"]} :: {r["test_id"]}')
if missing:
    print('missing:')
    for r in missing:
        print(f'- {r["id"]} :: {r["test_id"]} ({r["type"]}, {r["status"]})')
    sys.exit(1)
