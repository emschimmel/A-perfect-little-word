#!/usr/bin/env python3
import json, re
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
rows = [r for r in rows if not r['id'].isdigit()]

def js(s):
    return json.dumps(s, ensure_ascii=False)

out = []
out.append("import { test, expect } from '@playwright/test';")
out.append("")
out.append("// AUTO-GENERATED from roles/shared/ui-parity-manifest.md by scripts/generate-web-ui-parity-tests.py")
out.append("// Do not hand-edit. Update manifest, then regenerate.")
out.append("// Rows with web_status=done are active checks; others are fixme until implemented + data-testid exists.")
out.append("")
out.append("const rows = " + json.dumps(rows, ensure_ascii=False, indent=2) + ";")
out.append("")
out.append("test.describe('UI parity manifest (generated)', () => {")
out.append("  test('manifest has rows', async () => {")
out.append("    expect(rows.length).toBeGreaterThan(0);")
out.append("  });")
out.append("")
out.append("  for (const row of rows) {")
out.append("    const title = `${row.id} [${row.status}] ${row.test_id} :: ${row.label}`;")
out.append("    const run = row.status === 'done' ? test : test.fixme;")
out.append("    run(title, async ({ page }) => {")
out.append("      await page.goto('/');")
out.append("      const loc = page.getByTestId(row.test_id);")
out.append("      // Generic manifest-derived assertion: element should exist once parity row is done.")
out.append("      // Refine with interaction-specific assertions when the row becomes done.")
out.append("      await expect(loc.first(), row.id).toBeAttached();")
out.append("    });")
out.append("  }")
out.append("});")
out.append("")

path = root / 'WebClient/e2e/ui-parity.generated.spec.js'
path.write_text('\n'.join(out))
print(f'wrote {len(rows)} tests to {path}')
