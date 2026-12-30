#!/usr/bin/env python3
import json, re, sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
manifest_path = root / 'roles/shared/ui-parity-manifest.md'
webclient = root / 'WebClient'


def parse_rows():
    lines = manifest_path.read_text().splitlines()
    rows = []
    for line in lines:
        if line.startswith('| ') and not line.startswith('| id |') and not line.startswith('|---'):
            parts = [p.strip() for p in line.strip().strip('|').split('|')]
            if len(parts) >= 8 and parts[0] and parts[0] != 'scan #':
                rows.append({
                    'id': parts[0], 'type': parts[1], 'label': parts[2], 'source': parts[3],
                    'action': parts[4], 'status': parts[5], 'test_id': parts[6].strip('`'), 'notes': parts[7],
                })
    return [r for r in rows if not r['id'].isdigit()]


def generate_fixture(rows):
    out = webclient / 'e2e/ui-parity.manifest.json'
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(rows, ensure_ascii=False, indent=2) + '\n')
    print(f'wrote {len(rows)} rows to {out}')


def generate_tests(rows):
    out = webclient / 'e2e/ui-parity.generated.spec.js'
    out.parent.mkdir(parents=True, exist_ok=True)
    content = f"""import {{ test, expect }} from '@playwright/test';

// AUTO-GENERATED from roles/shared/ui-parity-manifest.md by scripts/web-ui-parity.py generate-tests
// Do not hand-edit. Update manifest, then regenerate.
// Rows with web_status=done are active checks; others are fixme until implemented + data-testid exists.

const rows = {json.dumps(rows, ensure_ascii=False, indent=2)};

test.describe('UI parity manifest (generated)', () => {{
  test('manifest has rows', async () => {{
    expect(rows.length).toBeGreaterThan(0);
  }});

  for (const row of rows) {{
    const title = `${{row.id}} [${{row.status}}] ${{row.test_id}} :: ${{row.label}}`;
    const run = row.status === 'done' ? test : test.fixme;
    run(title, async ({{ page }}) => {{
      await page.goto('/');
      const loc = page.getByTestId(row.test_id);
      await expect(loc.first(), row.id).toBeAttached();
    }});
  }}
}});
"""
    out.write_text(content)
    print(f'wrote {len(rows)} tests to {out}')


def check(rows):
    present = set()
    for path in [webclient/'index.html', *webclient.rglob('*')]:
        if path.is_file() and 'node_modules' not in path.parts:
            try:
                text = path.read_text(errors='ignore')
            except Exception:
                continue
            for m in re.finditer(r'data-testid=["\']([^"\']+)["\']', text):
                present.add(m.group(1))

    html = (webclient/'index.html').read_text(errors='ignore') if (webclient/'index.html').exists() else ''
    anchor_block = ''
    m = re.search(r'<div id="test-anchors".*?</div>', html, re.S)
    if m:
        anchor_block = m.group(0)
    anchor_only = set(re.findall(r'data-testid=["\']([^"\']+)["\']', anchor_block))
    for tid in list(anchor_only):
        if html.replace(anchor_block, '').count(f'data-testid="{tid}"') > 0 or html.replace(anchor_block, '').count(f"data-testid='{tid}'") > 0:
            anchor_only.discard(tid); continue
        found_real = False
        for path in (webclient/'src').rglob('*'):
            if path.is_file():
                try:
                    t = path.read_text(errors='ignore')
                except Exception:
                    continue
                if f'data-testid="{tid}"' in t or f"data-testid='{tid}'" in t:
                    found_real = True; break
        if found_real:
            anchor_only.discard(tid)

    missing = [r for r in rows if r['test_id'] not in present]
    real = [r for r in rows if r['test_id'] in present and r['test_id'] not in anchor_only]
    print(f'covered {len(rows)-len(missing)}/{len(rows)} manifest test_ids ({len(real)} real, {len(anchor_only)} placeholder anchors)')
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
    if anchor_only:
        sys.exit(2)


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'all'
    rows = parse_rows()
    if cmd in ('generate-fixture', 'all'):
        generate_fixture(rows)
    if cmd in ('generate-tests', 'all'):
        generate_tests(rows)
    if cmd == 'check':
        check(rows)
    if cmd == 'all':
        # generate only; check is separate explicit gate
        pass
