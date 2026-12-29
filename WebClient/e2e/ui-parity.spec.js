import { test, expect } from '@playwright/test';
import rows from './ui-parity.manifest.json' with { type: 'json' };

// Generated scaffold from roles/shared/ui-parity-manifest.md.
// Rows with web_status=done become active checks; others are tracked as fixme.
// As WebClient gets data-testid attributes and deterministic test setup,
// promote rows from fixme to active and refine assertions.

test.describe('UI parity manifest (WebClient)', () => {
  test('manifest fixture loaded', async () => {
    expect(rows.length).toBeGreaterThan(0);
  });

  for (const row of rows) {
    const title = `${row.id} [${row.status}] ${row.test_id}`;
    const run = row.status === 'done' ? test : test.fixme;

    run(title, async ({ page }) => {
      await page.goto('/');
      // Default smoke assertion: element exists in DOM when this row is marked done.
      // Refine per-row (click/open modal/navigate tab) as parity matures.
      await expect(page.locator(`[data-testid="${row.test_id}"]`).first()).toBeAttached();
    });
  }
});
